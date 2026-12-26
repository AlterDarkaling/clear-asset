import '../../core/utils/date_key.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/pay_cycle_repository.dart';
import '../models/asset_category.dart';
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

  /// Resolves the scheduled start date (`YYYY-MM-DD`) of the active pay cycle
  /// covering [todayKey] when no persisted `PayCycleRow` covers [todayKey] yet.
  String resolveScheduledCycleStartDate({
    required String todayKey,
    required PaydayConfig config,
  }) {
    final todayDt = DateKey.parse(todayKey);
    final nextYear = todayDt.month == 12 ? todayDt.year + 1 : todayDt.year;
    final nextMonth = todayDt.month == 12 ? 1 : todayDt.month + 1;
    final nextScheduledStart = computeScheduledStartDate(
      year: nextYear,
      month: nextMonth,
      config: config,
    );
    if (!DateKey.isAfter(nextScheduledStart, todayKey)) {
      return nextScheduledStart;
    }

    final thisScheduledStart = computeScheduledStartDate(
      year: todayDt.year,
      month: todayDt.month,
      config: config,
    );
    if (!DateKey.isAfter(thisScheduledStart, todayKey)) {
      return thisScheduledStart;
    }

    final prevYear = todayDt.month == 1 ? todayDt.year - 1 : todayDt.year;
    final prevMonth = todayDt.month == 1 ? 12 : todayDt.month - 1;
    return computeScheduledStartDate(
      year: prevYear,
      month: prevMonth,
      config: config,
    );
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

    return recent
        .map(
          (cycle) => _evaluateWithIndex(
            cycle: cycle,
            todayKey: todayKey,
            accounts: accounts,
            index: index,
            adjustments: adjustments,
          ),
        )
        .toList(growable: false);
  }

  /// Returns all adjustments whose [CycleAdjustmentRow.recordDate] falls inside
  /// `[cycle.startDate, cycle.endDate]`.
  static List<CycleAdjustmentRow> adjustmentsInCycle(
    List<CycleAdjustmentRow> adjustments,
    PayCycleRow cycle,
  ) {
    return adjustments
        .where(
          (a) =>
              a.recordDate.compareTo(cycle.startDate) >= 0 &&
              a.recordDate.compareTo(cycle.endDate) <= 0,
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
    final isInProgress = !DateKey.isAfter(todayKey, cycle.endDate);
    final cutoffDate = isInProgress ? todayKey : cycle.endDate;
    final remainingDays = isInProgress
        ? DateKey.daysBetween(todayKey, DateKey.addDays(cycle.endDate, 1))
        : 0;

    final includedLiquidIds = <String>{
      for (final a in accounts)
        if (a.includeInTotal &&
            (AssetCategory.fromStorage(a.category) == AssetCategory.liquid ||
                AssetCategory.fromStorage(a.category) ==
                    AssetCategory.liability))
          a.id,
    };

    final allLiquidDates = includedLiquidIds.isEmpty
        ? const <String>[]
        : index.distinctDates(
            maxDate: cutoffDate,
            accountIds: includedLiquidIds,
          );
    final cycleDates = allLiquidDates
        .where((d) => d.compareTo(cycle.startDate) >= 0)
        .toList(growable: false);
    final preCycleDates = allLiquidDates
        .where((d) => d.compareTo(cycle.startDate) < 0)
        .toList(growable: false);

    if (cycleDates.isEmpty) {
      return PayCycleReport(
        cycleKey: cycle.cycleKey,
        startDate: cycle.startDate,
        endDate: cycle.endDate,
        startRefDate: null,
        endRefDate: null,
        carriedFromDate: null,
        dataStatus: PayCycleDataStatus.noSnapshot,
        isInProgress: isInProgress,
        elapsedDays: 0,
        remainingDays: remainingDays,
        isManualOverride: cycle.isManualOverride,
        isFirstCycleFallback: preCycleDates.isEmpty,
        startLiquidNetCents: 0,
        endLiquidNetCents: 0,
        liquidNetDeltaCents: 0,
        totalSalaryCents: 0,
        totalOtherInflowCents: 0,
        totalToInvestmentCents: 0,
        totalFromInvestmentCents: 0,
        netExcludedInflowCents: 0,
        estimatedSpendingCents: 0,
        dailyAverageCents: 0,
        savingsRate: null,
        hasNegativeSpendingWarning: false,
        hasConfirmedSalary: false,
      );
    }

    if (preCycleDates.isEmpty && cycleDates.length == 1) {
      final startRefDate = cycleDates.first;
      final startLiquidNetCents =
          index.evaluateOn(startRefDate, accounts).liquidNetWorthCents;
      return PayCycleReport(
        cycleKey: cycle.cycleKey,
        startDate: cycle.startDate,
        endDate: cycle.endDate,
        startRefDate: startRefDate,
        endRefDate: startRefDate,
        carriedFromDate: null,
        dataStatus: PayCycleDataStatus.baselineOnly,
        isInProgress: isInProgress,
        elapsedDays: 0,
        remainingDays: remainingDays,
        isManualOverride: cycle.isManualOverride,
        isFirstCycleFallback: true,
        startLiquidNetCents: startLiquidNetCents,
        endLiquidNetCents: startLiquidNetCents,
        liquidNetDeltaCents: 0,
        totalSalaryCents: 0,
        totalOtherInflowCents: 0,
        totalToInvestmentCents: 0,
        totalFromInvestmentCents: 0,
        netExcludedInflowCents: 0,
        estimatedSpendingCents: 0,
        dailyAverageCents: 0,
        savingsRate: null,
        hasNegativeSpendingWarning: false,
        hasConfirmedSalary: false,
      );
    }

    final bool isFirstCycleFallback;
    final String startRefDate;
    final String? carriedFromDate;
    if (preCycleDates.isNotEmpty) {
      isFirstCycleFallback = false;
      startRefDate = DateKey.addDays(cycle.startDate, -1);
      carriedFromDate = preCycleDates.last;
    } else {
      isFirstCycleFallback = true;
      startRefDate = cycleDates.first;
      carriedFromDate = null;
    }

    final endRefDate = cycleDates.last;
    final startLiquidNetCents =
        index.evaluateOn(startRefDate, accounts).liquidNetWorthCents;
    final endLiquidNetCents =
        index.evaluateOn(endRefDate, accounts).liquidNetWorthCents;
    final liquidNetDeltaCents = endLiquidNetCents - startLiquidNetCents;
    final elapsedDays = DateKey.daysBetween(startRefDate, endRefDate);

    final adjSummary = ValuationEngine.summarizeAdjustmentsInWindow(
      adjustments,
      afterExclusive: startRefDate,
      upToInclusive: endRefDate,
    );
    final totalSalaryCents = adjSummary.totalSalaryCents;
    final totalOtherInflowCents = adjSummary.totalOtherInflowCents;
    final totalToInvestmentCents = adjSummary.totalToInvestmentCents;
    final totalFromInvestmentCents = adjSummary.totalFromInvestmentCents;
    final netExcludedInflowCents = adjSummary.netExcludedInflowCents;
    final hasConfirmedSalary = totalSalaryCents > 0;
    final estimatedSpendingCents =
        (startLiquidNetCents - endLiquidNetCents) + netExcludedInflowCents;
    final dailyAverageCents = estimatedSpendingCents ~/ elapsedDays;

    final incomeBaseCents = totalSalaryCents + totalOtherInflowCents;
    final double? savingsRate =
        (totalSalaryCents > 0 && estimatedSpendingCents >= 0)
            ? (incomeBaseCents - estimatedSpendingCents) / incomeBaseCents
            : null;

    return PayCycleReport(
      cycleKey: cycle.cycleKey,
      startDate: cycle.startDate,
      endDate: cycle.endDate,
      startRefDate: startRefDate,
      endRefDate: endRefDate,
      carriedFromDate: carriedFromDate,
      dataStatus: PayCycleDataStatus.ready,
      isInProgress: isInProgress,
      elapsedDays: elapsedDays,
      remainingDays: remainingDays,
      isManualOverride: cycle.isManualOverride,
      isFirstCycleFallback: isFirstCycleFallback,
      startLiquidNetCents: startLiquidNetCents,
      endLiquidNetCents: endLiquidNetCents,
      liquidNetDeltaCents: liquidNetDeltaCents,
      totalSalaryCents: totalSalaryCents,
      totalOtherInflowCents: totalOtherInflowCents,
      totalToInvestmentCents: totalToInvestmentCents,
      totalFromInvestmentCents: totalFromInvestmentCents,
      netExcludedInflowCents: netExcludedInflowCents,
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
