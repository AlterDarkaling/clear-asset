import 'asset_category.dart';

/// Time-window selector for trend charts.
enum TrendRange {
  days7('7天'),
  days30('30天'),
  monthly('按月'),
  yearly('按年'),
  all('全部');

  const TrendRange(this.displayName);

  final String displayName;
}

/// Primary valuation metric plotted in trend and structure charts.
enum TrendMetric {
  netWorth('净资产'),
  totalAsset('总资产'),
  totalLiability('负债');

  const TrendMetric(this.displayName);

  final String displayName;
}

/// Non-expense cashflow adjustment types attached to a pay cycle.
enum AdjustmentType {
  salary('salary', '工资'),
  otherInflow('other_inflow', '其他收入'),
  toInvestment('to_investment', '转入投资'),
  fromInvestment('from_investment', '投资赎回');

  const AdjustmentType(this.storageValue, this.displayName);

  final String storageValue;
  final String displayName;

  static AdjustmentType fromStorage(String value) {
    for (final type in AdjustmentType.values) {
      if (type.storageValue == value) {
        return type;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown AdjustmentType');
  }
}

/// Semantic gain/loss color preference across charts and delta indicators.
enum GainLossColorScheme {
  greenUpRedDown('green_up_red_down', '绿涨红跌'),
  redUpGreenDown('red_up_green_down', '红涨绿跌');

  const GainLossColorScheme(this.storageValue, this.displayName);

  final String storageValue;
  final String displayName;

  static GainLossColorScheme fromStorage(String value) {
    for (final scheme in GainLossColorScheme.values) {
      if (scheme.storageValue == value) {
        return scheme;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown GainLossColorScheme');
  }
}

/// Portfolio valuation aggregated at a single calendar [dateKey].
final class PortfolioValuation {
  const PortfolioValuation({
    required this.dateKey,
    required this.totalLiquidCents,
    required this.totalInvestmentCents,
    required this.totalAssetCents,
    required this.totalLiabilityCents,
    required this.netWorthCents,
    required this.liquidNetWorthCents,
    required this.debtRatio,
  });

  final String dateKey;
  final int totalLiquidCents;
  final int totalInvestmentCents;
  final int totalAssetCents;
  final int totalLiabilityCents;
  final int netWorthCents;
  final int liquidNetWorthCents;

  /// Ratio `totalLiabilityCents / totalAssetCents`.
  ///
  /// `null` is a sentinel for `totalAssetCents == 0 && totalLiabilityCents > 0`
  /// (rendered as `>100%`). `0.0` when both asset and liability are `0`.
  final double? debtRatio;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PortfolioValuation &&
        other.dateKey == dateKey &&
        other.totalLiquidCents == totalLiquidCents &&
        other.totalInvestmentCents == totalInvestmentCents &&
        other.totalAssetCents == totalAssetCents &&
        other.totalLiabilityCents == totalLiabilityCents &&
        other.netWorthCents == netWorthCents &&
        other.liquidNetWorthCents == liquidNetWorthCents &&
        other.debtRatio == debtRatio;
  }

  @override
  int get hashCode => Object.hash(
        dateKey,
        totalLiquidCents,
        totalInvestmentCents,
        totalAssetCents,
        totalLiabilityCents,
        netWorthCents,
        liquidNetWorthCents,
        debtRatio,
      );

  @override
  String toString() =>
      'PortfolioValuation(dateKey: $dateKey, netWorthCents: $netWorthCents, '
      'totalAssetCents: $totalAssetCents, totalLiabilityCents: $totalLiabilityCents, '
      'debtRatio: $debtRatio)';
}

/// A single sampled node along a valuation trend line.
final class TrendPoint {
  const TrendPoint({
    required this.dateKey,
    required this.valueCents,
    required this.deltaFromPreviousCents,
  });

  final String dateKey;
  final int valueCents;

  /// Change vs the preceding sampled point, or `null` for the first node.
  final int? deltaFromPreviousCents;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrendPoint &&
        other.dateKey == dateKey &&
        other.valueCents == valueCents &&
        other.deltaFromPreviousCents == deltaFromPreviousCents;
  }

  @override
  int get hashCode => Object.hash(dateKey, valueCents, deltaFromPreviousCents);

  @override
  String toString() =>
      'TrendPoint(dateKey: $dateKey, valueCents: $valueCents, '
      'deltaFromPreviousCents: $deltaFromPreviousCents)';
}

/// Monthly stacked asset & liability composition bar.
final class MonthlyCategoryStackPoint {
  const MonthlyCategoryStackPoint({
    required this.monthKey,
    required this.liquidCents,
    required this.investmentCents,
    this.liabilityCents = 0,
  });

  /// Month identifier in `YYYY-MM` format.
  final String monthKey;
  final int liquidCents;
  final int investmentCents;
  final int liabilityCents;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MonthlyCategoryStackPoint &&
        other.monthKey == monthKey &&
        other.liquidCents == liquidCents &&
        other.investmentCents == investmentCents &&
        other.liabilityCents == liabilityCents;
  }

  @override
  int get hashCode =>
      Object.hash(monthKey, liquidCents, investmentCents, liabilityCents);

  @override
  String toString() =>
      'MonthlyCategoryStackPoint(monthKey: $monthKey, '
      'liquidCents: $liquidCents, investmentCents: $investmentCents, '
      'liabilityCents: $liabilityCents)';
}

/// Ranked account balance entry with its proportion of the selected scope.
final class AccountBalanceRankItem {
  const AccountBalanceRankItem({
    required this.accountId,
    required this.accountName,
    required this.category,
    required this.iconKey,
    required this.accentColor,
    required this.balanceCents,
    required this.shareRatio,
    this.includeInTotal = true,
  });

  final String accountId;
  final String accountName;
  final AssetCategory category;
  final String iconKey;
  final int accentColor;
  final int balanceCents;
  final double shareRatio;
  final bool includeInTotal;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AccountBalanceRankItem &&
        other.accountId == accountId &&
        other.accountName == accountName &&
        other.category == category &&
        other.iconKey == iconKey &&
        other.accentColor == accentColor &&
        other.balanceCents == balanceCents &&
        other.shareRatio == shareRatio &&
        other.includeInTotal == includeInTotal;
  }

  @override
  int get hashCode => Object.hash(
        accountId,
        accountName,
        category,
        iconKey,
        accentColor,
        balanceCents,
        shareRatio,
        includeInTotal,
      );

  @override
  String toString() =>
      'AccountBalanceRankItem(accountId: $accountId, '
      'accountName: $accountName, balanceCents: $balanceCents)';
}

/// Per-account balance change across a summary period.
final class AccountDeltaItem {
  const AccountDeltaItem({
    required this.accountId,
    required this.accountName,
    required this.category,
    required this.iconKey,
    required this.accentColor,
    required this.startCents,
    required this.endCents,
    required this.deltaCents,
    this.includeInTotal = true,
  });

  final String accountId;
  final String accountName;
  final AssetCategory category;
  final String iconKey;
  final int accentColor;
  final int startCents;
  final int endCents;
  final int deltaCents;
  final bool includeInTotal;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AccountDeltaItem &&
        other.accountId == accountId &&
        other.accountName == accountName &&
        other.category == category &&
        other.iconKey == iconKey &&
        other.accentColor == accentColor &&
        other.startCents == startCents &&
        other.endCents == endCents &&
        other.deltaCents == deltaCents &&
        other.includeInTotal == includeInTotal;
  }

  @override
  int get hashCode => Object.hash(
        accountId,
        accountName,
        category,
        iconKey,
        accentColor,
        startCents,
        endCents,
        deltaCents,
        includeInTotal,
      );

  @override
  String toString() =>
      'AccountDeltaItem(accountId: $accountId, accountName: $accountName, '
      'deltaCents: $deltaCents)';
}

/// Aggregated monthly net-worth summary and per-account delta breakdown.
final class MonthlySummary {
  const MonthlySummary({
    required this.year,
    required this.month,
    required this.startRefDate,
    required this.endRefDate,
    required this.endNetWorthCents,
    required this.netChangeCents,
    required this.netChangeRatio,
    required this.peakNetWorthCents,
    required this.peakDateKey,
    required this.troughNetWorthCents,
    required this.troughDateKey,
    required this.endDebtRatio,
    required this.debtRatioDelta,
    required this.accountDeltas,
    required this.isFirstMonthFallback,
  });

  final int year;
  final int month;
  final String startRefDate;
  final String endRefDate;
  final int endNetWorthCents;
  final int netChangeCents;

  /// Relative net-worth change vs start baseline, or `null` when baseline is 0.
  final double? netChangeRatio;

  final int peakNetWorthCents;
  final String peakDateKey;
  final int troughNetWorthCents;
  final String troughDateKey;

  /// End-of-month debt ratio (`null` represents the `>100%` sentinel).
  final double? endDebtRatio;

  /// Change in debt ratio vs start baseline (`null` when either ratio is `null`).
  final double? debtRatioDelta;

  final List<AccountDeltaItem> accountDeltas;
  final bool isFirstMonthFallback;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MonthlySummary &&
        other.year == year &&
        other.month == month &&
        other.startRefDate == startRefDate &&
        other.endRefDate == endRefDate &&
        other.endNetWorthCents == endNetWorthCents &&
        other.netChangeCents == netChangeCents &&
        other.netChangeRatio == netChangeRatio &&
        other.peakNetWorthCents == peakNetWorthCents &&
        other.peakDateKey == peakDateKey &&
        other.troughNetWorthCents == troughNetWorthCents &&
        other.troughDateKey == troughDateKey &&
        other.endDebtRatio == endDebtRatio &&
        other.debtRatioDelta == debtRatioDelta &&
        _listEquals(other.accountDeltas, accountDeltas) &&
        other.isFirstMonthFallback == isFirstMonthFallback;
  }

  @override
  int get hashCode => Object.hash(
        year,
        month,
        startRefDate,
        endRefDate,
        endNetWorthCents,
        netChangeCents,
        netChangeRatio,
        peakNetWorthCents,
        peakDateKey,
        troughNetWorthCents,
        troughDateKey,
        endDebtRatio,
        debtRatioDelta,
        Object.hashAll(accountDeltas),
        isFirstMonthFallback,
      );

  @override
  String toString() =>
      'MonthlySummary($year-${month.toString().padLeft(2, '0')}, '
      'endNetWorthCents: $endNetWorthCents, netChangeCents: $netChangeCents)';
}

/// One month's net-worth snapshot & monthly delta inside [YearlySummary].
final class YearlyMonthlyPoint {
  const YearlyMonthlyPoint({
    required this.monthKey,
    required this.month,
    required this.netWorthCents,
    required this.netChangeCents,
  });

  final String monthKey;
  final int month;
  final int netWorthCents;
  final int netChangeCents;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is YearlyMonthlyPoint &&
          other.monthKey == monthKey &&
          other.month == month &&
          other.netWorthCents == netWorthCents &&
          other.netChangeCents == netChangeCents;

  @override
  int get hashCode =>
      Object.hash(monthKey, month, netWorthCents, netChangeCents);
}

/// Aggregated yearly net-worth summary, monthly breakdown, and account deltas.
final class YearlySummary {
  const YearlySummary({
    required this.year,
    required this.startRefDate,
    required this.endRefDate,
    required this.endNetWorthCents,
    required this.netChangeCents,
    required this.netChangeRatio,
    required this.peakNetWorthCents,
    required this.peakDateKey,
    required this.troughNetWorthCents,
    required this.troughDateKey,
    required this.endDebtRatio,
    required this.debtRatioDelta,
    required this.monthlyPoints,
    required this.accountDeltas,
    required this.isFirstYearFallback,
  });

  final int year;
  final String startRefDate;
  final String endRefDate;
  final int endNetWorthCents;
  final int netChangeCents;
  final double? netChangeRatio;
  final int peakNetWorthCents;
  final String peakDateKey;
  final int troughNetWorthCents;
  final String troughDateKey;
  final double? endDebtRatio;
  final double? debtRatioDelta;
  final List<YearlyMonthlyPoint> monthlyPoints;
  final List<AccountDeltaItem> accountDeltas;
  final bool isFirstYearFallback;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is YearlySummary &&
        other.year == year &&
        other.startRefDate == startRefDate &&
        other.endRefDate == endRefDate &&
        other.endNetWorthCents == endNetWorthCents &&
        other.netChangeCents == netChangeCents &&
        other.netChangeRatio == netChangeRatio &&
        other.peakNetWorthCents == peakNetWorthCents &&
        other.peakDateKey == peakDateKey &&
        other.troughNetWorthCents == troughNetWorthCents &&
        other.troughDateKey == troughDateKey &&
        other.endDebtRatio == endDebtRatio &&
        other.debtRatioDelta == debtRatioDelta &&
        _listEquals(other.monthlyPoints, monthlyPoints) &&
        _listEquals(other.accountDeltas, accountDeltas) &&
        other.isFirstYearFallback == isFirstYearFallback;
  }

  @override
  int get hashCode => Object.hash(
        year,
        startRefDate,
        endRefDate,
        endNetWorthCents,
        netChangeCents,
        netChangeRatio,
        peakNetWorthCents,
        peakDateKey,
        troughNetWorthCents,
        troughDateKey,
        endDebtRatio,
        debtRatioDelta,
        Object.hashAll(monthlyPoints),
        Object.hashAll(accountDeltas),
        isFirstYearFallback,
      );
}

/// Data completeness status for a payday cycle's liquid/liability snapshots.
enum PayCycleDataStatus {
  /// No included liquid/liability snapshots exist in `[startDate, cutoffDate]`.
  noSnapshot,

  /// Exactly one distinct snapshot date exists (starting line recorded only).
  baselineOnly,

  /// Two or more distinct snapshot dates exist and spending can be estimated.
  ready,
}

/// Real-expense estimation report for a single pay cycle under the dated
/// income-exclusion model (`startRefDate < recordDate <= endRefDate`).
final class PayCycleReport {
  const PayCycleReport({
    required this.cycleKey,
    required this.startDate,
    required this.endDate,
    required this.startRefDate,
    required this.endRefDate,
    this.carriedFromDate,
    required this.dataStatus,
    required this.isInProgress,
    required this.elapsedDays,
    required this.remainingDays,
    required this.isManualOverride,
    required this.isFirstCycleFallback,
    required this.startLiquidNetCents,
    required this.endLiquidNetCents,
    required this.liquidNetDeltaCents,
    required this.totalSalaryCents,
    required this.totalOtherInflowCents,
    required this.totalToInvestmentCents,
    required this.totalFromInvestmentCents,
    required this.netExcludedInflowCents,
    required this.estimatedSpendingCents,
    required this.dailyAverageCents,
    required this.savingsRate,
    required this.hasNegativeSpendingWarning,
    required this.hasConfirmedSalary,
  });

  final String cycleKey;
  final String startDate;
  final String endDate;

  /// Opening anchor date (`startDate - 1` when pre-cycle snapshots exist, or
  /// the first snapshot date inside the cycle on first-cycle fallback), or
  /// `null` when [dataStatus] is [PayCycleDataStatus.noSnapshot].
  final String? startRefDate;

  /// Latest actual included liquid/liability snapshot date inside
  /// `[startDate, cutoffDate]`, or `null` when [dataStatus] is
  /// [PayCycleDataStatus.noSnapshot].
  final String? endRefDate;

  /// Latest actual liquid/liability snapshot date `<= startRefDate` when
  /// [startRefDate] is carried forward from an earlier date; `null` otherwise.
  final String? carriedFromDate;

  final PayCycleDataStatus dataStatus;
  final bool isInProgress;
  final int elapsedDays;
  final int remainingDays;
  final bool isManualOverride;

  /// `true` when no snapshot existed before [startDate] so [startRefDate] fell
  /// back to the first snapshot date inside the cycle.
  final bool isFirstCycleFallback;

  final int startLiquidNetCents;
  final int endLiquidNetCents;
  final int liquidNetDeltaCents;
  final int totalSalaryCents;
  final int totalOtherInflowCents;
  final int totalToInvestmentCents;
  final int totalFromInvestmentCents;

  /// Net excluded non-expense inflow strictly within
  /// `(startRefDate, endRefDate]`:
  /// `totalSalaryCents + totalOtherInflowCents + totalFromInvestmentCents - totalToInvestmentCents`.
  final int netExcludedInflowCents;

  /// `(startLiquidNetCents - endLiquidNetCents) + netExcludedInflowCents`.
  final int estimatedSpendingCents;

  final int dailyAverageCents;

  /// `(incomeBase - estimatedSpending) / incomeBase` where
  /// `incomeBase = totalSalaryCents + totalOtherInflowCents`, or `null` when
  /// [dataStatus] is not [PayCycleDataStatus.ready], `totalSalaryCents <= 0`,
  /// or `estimatedSpendingCents < 0` ([hasNegativeSpendingWarning] is `true`).
  final double? savingsRate;

  final bool hasNegativeSpendingWarning;
  final bool hasConfirmedSalary;

  /// Liquid balance drop from opening anchor to end snapshot (`-liquidNetDeltaCents`).
  int get balanceDropCents => startLiquidNetCents - endLiquidNetCents;

  /// Whether [startRefDate] carried forward an earlier pre-cycle snapshot date.
  bool get isStartCarriedForward =>
      carriedFromDate != null &&
      startRefDate != null &&
      carriedFromDate != startRefDate;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PayCycleReport &&
        other.cycleKey == cycleKey &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.startRefDate == startRefDate &&
        other.endRefDate == endRefDate &&
        other.carriedFromDate == carriedFromDate &&
        other.dataStatus == dataStatus &&
        other.isInProgress == isInProgress &&
        other.elapsedDays == elapsedDays &&
        other.remainingDays == remainingDays &&
        other.isManualOverride == isManualOverride &&
        other.isFirstCycleFallback == isFirstCycleFallback &&
        other.startLiquidNetCents == startLiquidNetCents &&
        other.endLiquidNetCents == endLiquidNetCents &&
        other.liquidNetDeltaCents == liquidNetDeltaCents &&
        other.totalSalaryCents == totalSalaryCents &&
        other.totalOtherInflowCents == totalOtherInflowCents &&
        other.totalToInvestmentCents == totalToInvestmentCents &&
        other.totalFromInvestmentCents == totalFromInvestmentCents &&
        other.netExcludedInflowCents == netExcludedInflowCents &&
        other.estimatedSpendingCents == estimatedSpendingCents &&
        other.dailyAverageCents == dailyAverageCents &&
        other.savingsRate == savingsRate &&
        other.hasNegativeSpendingWarning == hasNegativeSpendingWarning &&
        other.hasConfirmedSalary == hasConfirmedSalary;
  }

  @override
  int get hashCode => Object.hashAll([
        cycleKey,
        startDate,
        endDate,
        startRefDate,
        endRefDate,
        carriedFromDate,
        dataStatus,
        isInProgress,
        elapsedDays,
        remainingDays,
        isManualOverride,
        isFirstCycleFallback,
        startLiquidNetCents,
        endLiquidNetCents,
        liquidNetDeltaCents,
        totalSalaryCents,
        totalOtherInflowCents,
        totalToInvestmentCents,
        totalFromInvestmentCents,
        netExcludedInflowCents,
        estimatedSpendingCents,
        dailyAverageCents,
        savingsRate,
        hasNegativeSpendingWarning,
        hasConfirmedSalary,
      ]);

  @override
  String toString() =>
      'PayCycleReport(cycleKey: $cycleKey, status: $dataStatus, '
      'estimatedSpendingCents: $estimatedSpendingCents, '
      'savingsRate: $savingsRate)';
}

/// Aggregated non-expense adjustments strictly inside a half-open window
/// `(afterExclusive, upToInclusive]`.
final class AdjustmentWindowSummary {
  const AdjustmentWindowSummary({
    required this.count,
    required this.totalSalaryCents,
    required this.totalOtherInflowCents,
    required this.totalToInvestmentCents,
    required this.totalFromInvestmentCents,
  });

  final int count;
  final int totalSalaryCents;
  final int totalOtherInflowCents;
  final int totalToInvestmentCents;
  final int totalFromInvestmentCents;

  /// Net excluded non-expense inflow:
  /// `salary + otherInflow + fromInvestment - toInvestment`.
  int get netExcludedInflowCents =>
      totalSalaryCents +
      totalOtherInflowCents +
      totalFromInvestmentCents -
      totalToInvestmentCents;

  bool get hasAdjustments => count > 0;
}

/// Net balance / real-spending change across a calendar-day comparison window
/// in integer cents.
class BalanceComparisonPeriod {
  const BalanceComparisonPeriod({
    required this.startRefDate,
    required this.endRefDate,
    required this.elapsedDays,
    required this.startNetWorthCents,
    required this.endNetWorthCents,
    required this.deltaCents,
    required this.dailyAverageDeltaCents,
    this.excludedInflowCents = 0,
    this.adjustmentCount = 0,
    this.isFirstMonthFallback = false,
  });

  final String startRefDate;
  final String endRefDate;
  final int elapsedDays;
  final int startNetWorthCents;
  final int endNetWorthCents;

  /// Net change after subtracting [excludedInflowCents] inside
  /// `(startRefDate, endRefDate]`. Negative values mean net spending.
  final int deltaCents;
  final int dailyAverageDeltaCents;

  /// Net non-expense inflow excluded strictly inside `(startRefDate, endRefDate]`.
  final int excludedInflowCents;

  /// Number of dated exclusion rows matched strictly inside
  /// `(startRefDate, endRefDate]`.
  final int adjustmentCount;
  final bool isFirstMonthFallback;

  /// Whether at least one dated exclusion fell inside `(startRefDate, endRefDate]`.
  bool get hasAdjustments => adjustmentCount > 0 || excludedInflowCents != 0;

  /// Positive integer cents spent during the window (`-deltaCents`).
  int get spendingCents => -deltaCents;

  /// Daily average spending in integer cents (`spendingCents ~/ elapsedDays`).
  int get dailyAverageSpendingCents =>
      elapsedDays > 0 ? spendingCents ~/ elapsedDays : 0;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BalanceComparisonPeriod &&
        other.startRefDate == startRefDate &&
        other.endRefDate == endRefDate &&
        other.elapsedDays == elapsedDays &&
        other.startNetWorthCents == startNetWorthCents &&
        other.endNetWorthCents == endNetWorthCents &&
        other.deltaCents == deltaCents &&
        other.dailyAverageDeltaCents == dailyAverageDeltaCents &&
        other.excludedInflowCents == excludedInflowCents &&
        other.adjustmentCount == adjustmentCount &&
        other.isFirstMonthFallback == isFirstMonthFallback;
  }

  @override
  int get hashCode => Object.hash(
        startRefDate,
        endRefDate,
        elapsedDays,
        startNetWorthCents,
        endNetWorthCents,
        deltaCents,
        dailyAverageDeltaCents,
        excludedInflowCents,
        adjustmentCount,
        isFirstMonthFallback,
      );
}

/// Quick snapshot comparisons (`距上次记账` & `月初至今` / `本周期至今`) in integer cents.
class RecentBalanceComparison {
  const RecentBalanceComparison({
    this.latestDateKey,
    this.sinceLastRecord,
    this.sinceMonthStart,
    this.isCycleScoped = false,
    this.isLiquidOnly = false,
  });

  final String? latestDateKey;
  final BalanceComparisonPeriod? sinceLastRecord;
  final BalanceComparisonPeriod? sinceMonthStart;
  final bool isCycleScoped;
  final bool isLiquidOnly;

  BalanceComparisonPeriod? get sincePeriodStart => sinceMonthStart;

  bool get isEmpty => sinceLastRecord == null && sinceMonthStart == null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecentBalanceComparison &&
        other.latestDateKey == latestDateKey &&
        other.sinceLastRecord == sinceLastRecord &&
        other.sinceMonthStart == sinceMonthStart &&
        other.isCycleScoped == isCycleScoped &&
        other.isLiquidOnly == isLiquidOnly;
  }

  @override
  int get hashCode => Object.hash(
        latestDateKey,
        sinceLastRecord,
        sinceMonthStart,
        isCycleScoped,
        isLiquidOnly,
      );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
