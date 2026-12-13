import '../../core/utils/date_key.dart';
import '../../data/db/app_database.dart';
import '../models/asset_category.dart';
import '../models/valuation_models.dart';
import 'valuation_engine.dart';

/// Pure, deterministic monthly net-worth summary and per-account delta service.
///
/// Compares the target month's end (`min(monthEnd, todayKey)`) against the
/// previous month-end baseline. For a user's first-ever month (no snapshots on
/// or before previous month-end), falls back to the earliest snapshot date
/// within that month and sets `MonthlySummary.isFirstMonthFallback = true`.
final class MonthlySummaryService {
  const MonthlySummaryService({
    this.valuationEngine = const ValuationEngine(),
  });

  final ValuationEngine valuationEngine;

  /// Builds the [MonthlySummary] for [year]-[month] (`month` in `1..12`) as of
  /// [todayKey].
  ///
  /// Throws an [ArgumentError] if [year]-[month] begins after [todayKey].
  ///
  /// `netChangeRatio` is computed as `netChangeCents / startNetWorthCents.abs()`
  /// when `startNetWorthCents != 0` (so climbing out of negative net worth
  /// yields a positive percentage improvement), and `null` when
  /// `startNetWorthCents == 0` to avoid division by zero.
  MonthlySummary buildSummary({
    required int year,
    required int month,
    required String todayKey,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    bool includeExcluded = false,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    DateKey.parse(todayKey);

    final monthStartDate = DateKey.format(DateTime(year, month, 1));
    if (monthStartDate.compareTo(todayKey) > 0) {
      throw ArgumentError.value(
        '$year-${month.toString().padLeft(2, '0')}',
        'year/month',
        'Cannot build monthly summary for a future month after $todayKey',
      );
    }

    final monthEndDate = DateKey.monthEnd(year, month);
    final endRefDate =
        monthEndDate.compareTo(todayKey) > 0 ? todayKey : monthEndDate;
    final prevMonthEnd = DateKey.addDays(monthStartDate, -1);

    final index = valuationEngine.buildIndex(snapshots);
    final earliest = index.earliestDate;

    final String startRefDate;
    final bool isFirstMonthFallback;
    if (earliest != null && earliest.compareTo(prevMonthEnd) <= 0) {
      startRefDate = prevMonthEnd;
      isFirstMonthFallback = false;
    } else if (earliest != null &&
        earliest.compareTo(monthStartDate) >= 0 &&
        earliest.compareTo(endRefDate) <= 0) {
      startRefDate = earliest;
      isFirstMonthFallback = true;
    } else {
      startRefDate = prevMonthEnd;
      isFirstMonthFallback = false;
    }

    final startValuation = index.evaluateOn(
      startRefDate,
      accounts,
      includeExcluded: includeExcluded,
    );
    final endValuation = index.evaluateOn(
      endRefDate,
      accounts,
      includeExcluded: includeExcluded,
    );

    final netChangeCents =
        endValuation.netWorthCents - startValuation.netWorthCents;
    final double? netChangeRatio = startValuation.netWorthCents == 0
        ? null
        : netChangeCents / startValuation.netWorthCents.abs();

    final double? debtRatioDelta =
        (startValuation.debtRatio != null && endValuation.debtRatio != null)
            ? endValuation.debtRatio! - startValuation.debtRatio!
            : null;

    // Scan daily net worth within the month (starting from earliest snapshot
    // date on first-ever month to avoid synthetic leading zero troughs).
    final scanStartDate = isFirstMonthFallback ? startRefDate : monthStartDate;
    final scanStartDt = DateKey.parse(scanStartDate);
    final endRefDt = DateKey.parse(endRefDate);
    final totalDays = _calendarDaysBetween(scanStartDt, endRefDt);

    late int peakNetWorthCents;
    late String peakDateKey;
    late int troughNetWorthCents;
    late String troughDateKey;

    for (var i = 0; i <= totalDays; i++) {
      final dayKey = DateKey.format(
        DateTime(scanStartDt.year, scanStartDt.month, scanStartDt.day + i),
      );
      final dayValuation = index.evaluateOn(
        dayKey,
        accounts,
        includeExcluded: includeExcluded,
      );
      final nw = dayValuation.netWorthCents;
      if (i == 0) {
        peakNetWorthCents = nw;
        peakDateKey = dayKey;
        troughNetWorthCents = nw;
        troughDateKey = dayKey;
      } else {
        if (nw > peakNetWorthCents) {
          peakNetWorthCents = nw;
          peakDateKey = dayKey;
        }
        if (nw < troughNetWorthCents) {
          troughNetWorthCents = nw;
          troughDateKey = dayKey;
        }
      }
    }

    final deltaCandidates = <_DeltaCandidate>[];
    for (final account in accounts) {
      if (!includeExcluded && !account.includeInTotal) continue;
      final startCents = index.effectiveBalanceOn(account.id, startRefDate);
      final endCents = index.effectiveBalanceOn(account.id, endRefDate);
      final deltaCents = endCents - startCents;
      if (deltaCents == 0) continue;

      deltaCandidates.add(
        _DeltaCandidate(
          sortOrder: account.sortOrder,
          item: AccountDeltaItem(
            accountId: account.id,
            accountName: account.name,
            category: AssetCategory.fromStorage(account.category),
            iconKey: account.iconKey,
            accentColor: account.accentColor,
            startCents: startCents,
            endCents: endCents,
            deltaCents: deltaCents,
            includeInTotal: account.includeInTotal,
          ),
        ),
      );
    }

    deltaCandidates.sort((a, b) {
      final absCmp = b.item.deltaCents.abs().compareTo(
            a.item.deltaCents.abs(),
          );
      if (absCmp != 0) return absCmp;
      final signedCmp = b.item.deltaCents.compareTo(a.item.deltaCents);
      if (signedCmp != 0) return signedCmp;
      final sortCmp = a.sortOrder.compareTo(b.sortOrder);
      if (sortCmp != 0) return sortCmp;
      final nameCmp = a.item.accountName.compareTo(b.item.accountName);
      if (nameCmp != 0) return nameCmp;
      return a.item.accountId.compareTo(b.item.accountId);
    });

    return MonthlySummary(
      year: year,
      month: month,
      startRefDate: startRefDate,
      endRefDate: endRefDate,
      endNetWorthCents: endValuation.netWorthCents,
      netChangeCents: netChangeCents,
      netChangeRatio: netChangeRatio,
      peakNetWorthCents: peakNetWorthCents,
      peakDateKey: peakDateKey,
      troughNetWorthCents: troughNetWorthCents,
      troughDateKey: troughDateKey,
      endDebtRatio: endValuation.debtRatio,
      debtRatioDelta: debtRatioDelta,
      accountDeltas: deltaCandidates
          .map((c) => c.item)
          .toList(growable: false),
      isFirstMonthFallback: isFirstMonthFallback,
    );
  }

  /// Builds the [YearlySummary] for [year] as of [todayKey].
  ///
  /// Throws an [ArgumentError] if [year] begins after [todayKey].
  YearlySummary buildYearlySummary({
    required int year,
    required String todayKey,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    bool includeExcluded = false,
  }) {
    DateKey.parse(todayKey);

    final yearStartDate = DateKey.format(DateTime(year, 1, 1));
    if (yearStartDate.compareTo(todayKey) > 0) {
      throw ArgumentError.value(
        year,
        'year',
        'Cannot build yearly summary for a future year after $todayKey',
      );
    }

    final yearEndDate = DateKey.monthEnd(year, 12);
    final endRefDate =
        yearEndDate.compareTo(todayKey) > 0 ? todayKey : yearEndDate;
    final prevYearEnd = DateKey.addDays(yearStartDate, -1);

    final index = valuationEngine.buildIndex(snapshots);
    final earliest = index.earliestDate;

    final String startRefDate;
    final bool isFirstYearFallback;
    if (earliest != null && earliest.compareTo(prevYearEnd) <= 0) {
      startRefDate = prevYearEnd;
      isFirstYearFallback = false;
    } else if (earliest != null &&
        earliest.compareTo(yearStartDate) >= 0 &&
        earliest.compareTo(endRefDate) <= 0) {
      startRefDate = earliest;
      isFirstYearFallback = true;
    } else {
      startRefDate = prevYearEnd;
      isFirstYearFallback = false;
    }

    final startValuation = index.evaluateOn(
      startRefDate,
      accounts,
      includeExcluded: includeExcluded,
    );
    final endValuation = index.evaluateOn(
      endRefDate,
      accounts,
      includeExcluded: includeExcluded,
    );

    final netChangeCents =
        endValuation.netWorthCents - startValuation.netWorthCents;
    final double? netChangeRatio = startValuation.netWorthCents == 0
        ? null
        : netChangeCents / startValuation.netWorthCents.abs();

    final double? debtRatioDelta =
        (startValuation.debtRatio != null && endValuation.debtRatio != null)
            ? endValuation.debtRatio! - startValuation.debtRatio!
            : null;

    final scanStartDate = isFirstYearFallback ? startRefDate : yearStartDate;
    final scanStartDt = DateKey.parse(scanStartDate);
    final endRefDt = DateKey.parse(endRefDate);
    final totalDays = _calendarDaysBetween(scanStartDt, endRefDt);

    late int peakNetWorthCents;
    late String peakDateKey;
    late int troughNetWorthCents;
    late String troughDateKey;

    for (var i = 0; i <= totalDays; i++) {
      final dayKey = DateKey.format(
        DateTime(scanStartDt.year, scanStartDt.month, scanStartDt.day + i),
      );
      final dayValuation = index.evaluateOn(
        dayKey,
        accounts,
        includeExcluded: includeExcluded,
      );
      final nw = dayValuation.netWorthCents;
      if (i == 0) {
        peakNetWorthCents = nw;
        peakDateKey = dayKey;
        troughNetWorthCents = nw;
        troughDateKey = dayKey;
      } else {
        if (nw > peakNetWorthCents) {
          peakNetWorthCents = nw;
          peakDateKey = dayKey;
        }
        if (nw < troughNetWorthCents) {
          troughNetWorthCents = nw;
          troughDateKey = dayKey;
        }
      }
    }

    final monthlyPoints = <YearlyMonthlyPoint>[];
    for (var m = 1; m <= endRefDt.month; m++) {
      final mStart = DateKey.format(DateTime(year, m, 1));
      final mEnd = DateKey.monthEnd(year, m);
      final mEndRef = mEnd.compareTo(endRefDate) > 0 ? endRefDate : mEnd;
      final prevMEnd = DateKey.addDays(mStart, -1);
      final mStartRef = (earliest != null &&
              earliest.compareTo(prevMEnd) > 0 &&
              earliest.compareTo(mEndRef) <= 0)
          ? earliest
          : prevMEnd;

      final mStartVal = index.evaluateOn(
        mStartRef,
        accounts,
        includeExcluded: includeExcluded,
      );
      final mEndVal = index.evaluateOn(
        mEndRef,
        accounts,
        includeExcluded: includeExcluded,
      );
      final monthKey = '$year-${m.toString().padLeft(2, '0')}';
      monthlyPoints.add(
        YearlyMonthlyPoint(
          monthKey: monthKey,
          month: m,
          netWorthCents: mEndVal.netWorthCents,
          netChangeCents: mEndVal.netWorthCents - mStartVal.netWorthCents,
        ),
      );
    }

    final deltaCandidates = <_DeltaCandidate>[];
    for (final account in accounts) {
      if (!includeExcluded && !account.includeInTotal) continue;
      final startCents = index.effectiveBalanceOn(account.id, startRefDate);
      final endCents = index.effectiveBalanceOn(account.id, endRefDate);
      final deltaCents = endCents - startCents;
      if (deltaCents == 0) continue;

      deltaCandidates.add(
        _DeltaCandidate(
          sortOrder: account.sortOrder,
          item: AccountDeltaItem(
            accountId: account.id,
            accountName: account.name,
            category: AssetCategory.fromStorage(account.category),
            iconKey: account.iconKey,
            accentColor: account.accentColor,
            startCents: startCents,
            endCents: endCents,
            deltaCents: deltaCents,
            includeInTotal: account.includeInTotal,
          ),
        ),
      );
    }

    deltaCandidates.sort((a, b) {
      final absCmp = b.item.deltaCents.abs().compareTo(
            a.item.deltaCents.abs(),
          );
      if (absCmp != 0) return absCmp;
      final signedCmp = b.item.deltaCents.compareTo(a.item.deltaCents);
      if (signedCmp != 0) return signedCmp;
      final sortCmp = a.sortOrder.compareTo(b.sortOrder);
      if (sortCmp != 0) return sortCmp;
      final nameCmp = a.item.accountName.compareTo(b.item.accountName);
      if (nameCmp != 0) return nameCmp;
      return a.item.accountId.compareTo(b.item.accountId);
    });

    return YearlySummary(
      year: year,
      startRefDate: startRefDate,
      endRefDate: endRefDate,
      endNetWorthCents: endValuation.netWorthCents,
      netChangeCents: netChangeCents,
      netChangeRatio: netChangeRatio,
      peakNetWorthCents: peakNetWorthCents,
      peakDateKey: peakDateKey,
      troughNetWorthCents: troughNetWorthCents,
      troughDateKey: troughDateKey,
      endDebtRatio: endValuation.debtRatio,
      debtRatioDelta: debtRatioDelta,
      monthlyPoints: monthlyPoints,
      accountDeltas:
          deltaCandidates.map((c) => c.item).toList(growable: false),
      isFirstYearFallback: isFirstYearFallback,
    );
  }

  static int _calendarDaysBetween(DateTime start, DateTime end) {
    final startUtc = DateTime.utc(start.year, start.month, start.day);
    final endUtc = DateTime.utc(end.year, end.month, end.day);
    return endUtc.difference(startUtc).inDays;
  }
}

final class _DeltaCandidate {
  const _DeltaCandidate({
    required this.sortOrder,
    required this.item,
  });

  final int sortOrder;
  final AccountDeltaItem item;
}
