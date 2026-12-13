import '../../core/utils/date_key.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/pay_cycle_repository.dart';
import '../models/valuation_models.dart';
import 'valuation_engine.dart';

/// Pure, deterministic payday cycle scheduling and real-expense estimation
/// service.
///
/// All monetary math operates strictly in integer cents (`int`). Callers must
/// inject `todayKey` explicitly; this service never calls `DateTime.now()`.
final class PaydayExpenseService {
  const PaydayExpenseService({
    this.valuationEngine = const ValuationEngine(),
  });

  final ValuationEngine valuationEngine;

  static final RegExp _cycleKeyPattern = RegExp(r'^(\d{4})-(\d{2})$');

  /// Computes the scheduled start date (`YYYY-MM-DD`) for [year]-[month]
  /// (`month` in `1..12`) under [config].
  ///
  /// Uses the month's last calendar day when `config.isLastDay` is `true`,
  /// otherwise `config.paydayDay` (`1..28`). When `config.shiftWeekendToFriday`
  /// is enabled, Saturday shifts `-1` day and Sunday shifts `-2` days to Friday
  /// (which may cross into the previous month cleanly).
  String computeScheduledStartDate({
    required int year,
    required int month,
    required PaydayConfig config,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');

    final String baseDate;
    if (config.isLastDay) {
      baseDate = DateKey.monthEnd(year, month);
    } else {
      final day = config.paydayDay;
      if (day == null || day < 1 || day > 28) {
        throw ArgumentError.value(
          day,
          'config.paydayDay',
          'paydayDay must be between 1 and 28 when isLastDay is false',
        );
      }
      baseDate = DateKey.format(DateTime(year, month, day));
    }

    return config.shiftWeekendToFriday
        ? DateKey.shiftWeekendToFriday(baseDate)
        : baseDate;
  }

  /// Ensures a persisted [PayCycleRow] exists for [cycleKey] (`YYYY-MM`).
  ///
  /// If [cycleKey] is already persisted in [repo], returns the frozen cycle
  /// unchanged so historical cycles remain immutable when global payday rules
  /// change.
  ///
  /// Otherwise generates `startDate` via [computeScheduledStartDate] and
  /// `endDate` as `nextStartDate - 1 day` (reusing the persisted next cycle's
  /// `startDate` if present). Always preserves non-overlapping contiguity with
  /// any already-persisted adjacent cycles without mutating frozen history:
  /// - When the immediately preceding cycle is persisted, anchors `startDate`
  ///   to `prev.endDate + 1 day`. If that exceeds `endDate`, advances `endDate`
  ///   to `startDate` (1-day bridge cycle) when no next cycle is persisted, or
  ///   throws a [StateError] when both frozen neighbors leave zero calendar days.
  /// - When only the next cycle is persisted and scheduled `startDate` exceeds
  ///   `endDate`, clamps `startDate` to `endDate` (1-day non-overlapping cycle).
  Future<PayCycleRow> ensureCycleExists({
    required String cycleKey,
    required PaydayConfig config,
    required PayCycleRepository repo,
  }) async {
    final (year, month) = _parseCycleKey(cycleKey);

    final existing = await repo.getCycle(cycleKey);
    if (existing != null) {
      return existing;
    }

    final (prevYear, prevMonth) = _offsetMonth(year, month, -1);
    final (nextYear, nextMonth) = _offsetMonth(year, month, 1);
    final prevCycleKey = _formatCycleKey(prevYear, prevMonth);
    final nextCycleKey = _formatCycleKey(nextYear, nextMonth);

    var startDate = computeScheduledStartDate(
      year: year,
      month: month,
      config: config,
    );

    final nextCycle = await repo.getCycle(nextCycleKey);
    final nextStartDate = nextCycle?.startDate ??
        computeScheduledStartDate(
          year: nextYear,
          month: nextMonth,
          config: config,
        );
    var endDate = DateKey.addDays(nextStartDate, -1);

    final prevCycle = await repo.getCycle(prevCycleKey);
    if (prevCycle != null) {
      startDate = DateKey.addDays(prevCycle.endDate, 1);
      if (DateKey.isAfter(startDate, endDate)) {
        if (nextCycle != null) {
          throw StateError(
            'Cannot create non-overlapping cycle $cycleKey: persisted '
            'neighbors $prevCycleKey (ends ${prevCycle.endDate}) and '
            '$nextCycleKey (starts ${nextCycle.startDate}) leave no '
            'available calendar days.',
          );
        }
        endDate = startDate;
      }
    } else if (nextCycle != null && DateKey.isAfter(startDate, endDate)) {
      startDate = endDate;
    }

    final created = PayCycleRow(
      cycleKey: cycleKey,
      startDate: startDate,
      endDate: endDate,
      isManualOverride: false,
    );
    await repo.upsertCycle(created);
    return created;
  }

  /// Evaluates the real-expense report for [cycle] as of [todayKey].
  ///
  /// Throws an [ArgumentError] if [cycle] has an inverted date range or begins
  /// after [todayKey].
  PayCycleReport evaluateCycle({
    required PayCycleRow cycle,
    required String todayKey,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    required List<CycleAdjustmentRow> adjustments,
  }) {
    DateKey.parse(todayKey);
    _validateCycleDates(cycle);
    if (DateKey.isAfter(cycle.startDate, todayKey)) {
      throw ArgumentError.value(
        cycle.cycleKey,
        'cycle',
        'Cannot evaluate future pay cycle starting ${cycle.startDate} after $todayKey',
      );
    }

    final index = valuationEngine.buildIndex(snapshots);
    return _evaluateWithIndex(
      cycle: cycle,
      todayKey: todayKey,
      accounts: accounts,
      index: index,
      adjustments: adjustments,
    );
  }

  /// Evaluates up to [maxCycles] (default `6`) most recent non-future cycles
  /// (`cycle.startDate <= todayKey`) in chronological ascending order for the
  /// comparison bar chart.
  List<PayCycleReport> evaluateRecentCycles({
    required List<PayCycleRow> cycles,
    required String todayKey,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    required List<CycleAdjustmentRow> adjustments,
    int maxCycles = 6,
  }) {
    DateKey.parse(todayKey);
    if (maxCycles <= 0 || cycles.isEmpty) {
      return const [];
    }

    final eligible = <PayCycleRow>[];
    for (final cycle in cycles) {
      _validateCycleDates(cycle);
      if (!DateKey.isAfter(cycle.startDate, todayKey)) {
        eligible.add(cycle);
      }
    }
    if (eligible.isEmpty) {
      return const [];
    }

    eligible.sort((a, b) {
      final startCmp = a.startDate.compareTo(b.startDate);
      if (startCmp != 0) return startCmp;
      return a.cycleKey.compareTo(b.cycleKey);
    });

    final recent = eligible.length > maxCycles
        ? eligible.sublist(eligible.length - maxCycles)
        : eligible;

    final index = valuationEngine.buildIndex(snapshots);
    final adjustmentsByCycle = <String, List<CycleAdjustmentRow>>{};
    for (final adj in adjustments) {
      adjustmentsByCycle
          .putIfAbsent(adj.cycleKey, () => <CycleAdjustmentRow>[])
          .add(adj);
    }

    return recent
        .map(
          (cycle) => _evaluateWithIndex(
            cycle: cycle,
            todayKey: todayKey,
            accounts: accounts,
            index: index,
            adjustments: adjustmentsByCycle[cycle.cycleKey] ?? const [],
          ),
        )
        .toList(growable: false);
  }

  PayCycleReport _evaluateWithIndex({
    required PayCycleRow cycle,
    required String todayKey,
    required List<AccountRow> accounts,
    required SnapshotIndex index,
    required List<CycleAdjustmentRow> adjustments,
  }) {
    final endRefDate =
        cycle.endDate.compareTo(todayKey) > 0 ? todayKey : cycle.endDate;
    final defaultStartRef = DateKey.addDays(cycle.startDate, -1);
    final earliest = index.earliestDate;

    final String startRefDate;
    final bool isFirstCycleFallback;
    if (earliest != null && earliest.compareTo(defaultStartRef) <= 0) {
      startRefDate = defaultStartRef;
      isFirstCycleFallback = false;
    } else if (earliest != null && earliest.compareTo(endRefDate) <= 0) {
      startRefDate = earliest;
      isFirstCycleFallback = true;
    } else {
      startRefDate = cycle.startDate;
      isFirstCycleFallback = true;
    }

    final startValuation = index.evaluateOn(startRefDate, accounts);
    final endValuation = index.evaluateOn(endRefDate, accounts);

    final startLiquidNetCents = startValuation.liquidNetWorthCents;
    final endLiquidNetCents = endValuation.liquidNetWorthCents;
    final liquidNetDeltaCents = endLiquidNetCents - startLiquidNetCents;

    var totalSalaryCents = 0;
    var totalOtherInflowCents = 0;
    var totalToInvestmentCents = 0;
    var totalFromInvestmentCents = 0;
    var hasConfirmedSalary = false;

    for (final adj in adjustments) {
      if (adj.cycleKey != cycle.cycleKey) continue;
      switch (AdjustmentType.fromStorage(adj.type)) {
        case AdjustmentType.salary:
          totalSalaryCents += adj.amountCents;
          hasConfirmedSalary = true;
        case AdjustmentType.otherInflow:
          totalOtherInflowCents += adj.amountCents;
        case AdjustmentType.toInvestment:
          totalToInvestmentCents += adj.amountCents;
        case AdjustmentType.fromInvestment:
          totalFromInvestmentCents += adj.amountCents;
      }
    }

    final netExternalInflowCents = totalSalaryCents +
        totalOtherInflowCents +
        totalFromInvestmentCents -
        totalToInvestmentCents;

    final estimatedSpendingCents = netExternalInflowCents - liquidNetDeltaCents;
    final rawDays = DateKey.daysBetween(startRefDate, endRefDate);
    final elapsedDays = rawDays > 0 ? rawDays : 1;
    final dailyAverageCents = estimatedSpendingCents ~/ elapsedDays;

    final double? savingsRate = netExternalInflowCents > 0
        ? (netExternalInflowCents - estimatedSpendingCents) /
            netExternalInflowCents
        : null;

    return PayCycleReport(
      cycleKey: cycle.cycleKey,
      startDate: cycle.startDate,
      endDate: cycle.endDate,
      startRefDate: startRefDate,
      endRefDate: endRefDate,
      isManualOverride: cycle.isManualOverride,
      isFirstCycleFallback: isFirstCycleFallback,
      startLiquidNetCents: startLiquidNetCents,
      endLiquidNetCents: endLiquidNetCents,
      liquidNetDeltaCents: liquidNetDeltaCents,
      totalSalaryCents: totalSalaryCents,
      totalOtherInflowCents: totalOtherInflowCents,
      totalToInvestmentCents: totalToInvestmentCents,
      totalFromInvestmentCents: totalFromInvestmentCents,
      netExternalInflowCents: netExternalInflowCents,
      estimatedSpendingCents: estimatedSpendingCents,
      dailyAverageCents: dailyAverageCents,
      savingsRate: savingsRate,
      hasNegativeSpendingWarning: estimatedSpendingCents < 0,
      hasConfirmedSalary: hasConfirmedSalary,
    );
  }

  static void _validateCycleDates(PayCycleRow cycle) {
    DateKey.parse(cycle.startDate);
    DateKey.parse(cycle.endDate);
    if (DateKey.isAfter(cycle.startDate, cycle.endDate)) {
      throw ArgumentError.value(
        cycle.startDate,
        'cycle.startDate',
        'Cycle ${cycle.cycleKey} startDate cannot be after endDate ${cycle.endDate}',
      );
    }
  }

  static (int year, int month) _parseCycleKey(String cycleKey) {
    final match = _cycleKeyPattern.firstMatch(cycleKey);
    if (match == null) {
      throw FormatException('Invalid cycle key format: "$cycleKey"', cycleKey);
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    if (month < 1 || month > 12) {
      throw FormatException('Invalid cycle month in "$cycleKey"', cycleKey);
    }
    return (year, month);
  }

  static (int year, int month) _offsetMonth(int year, int month, int delta) {
    final total = (year * 12 + (month - 1)) + delta;
    final nextYear = total ~/ 12;
    final nextMonth = (total % 12) + 1;
    return (nextYear, nextMonth);
  }

  static String _formatCycleKey(int year, int month) {
    return '${year.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}';
  }
}
