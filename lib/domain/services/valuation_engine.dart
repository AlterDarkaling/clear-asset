import '../../core/utils/date_key.dart';
import '../../data/db/app_database.dart';
import '../models/asset_category.dart';
import '../models/valuation_models.dart';

/// Pre-indexed snapshot lookup table sorted ascending by `recordDate` per
/// account, enabling O(log N) carry-forward balance lookups across multi-year
/// scans.
final class SnapshotIndex {
  SnapshotIndex._(this._byAccount, this.earliestDate);

  /// Builds a deduplicated, chronologically sorted index from [snapshots].
  ///
  /// When duplicate `(accountId, recordDate)` entries exist in memory, the
  /// entry with the latest `updatedAt` (or later input position on ties) wins.
  factory SnapshotIndex.fromSnapshots(List<BalanceSnapshotRow> snapshots) {
    final perAccountByDate = <String, Map<String, BalanceSnapshotRow>>{};
    String? earliest;

    for (final row in snapshots) {
      if (earliest == null || row.recordDate.compareTo(earliest) < 0) {
        earliest = row.recordDate;
      }
      final byDate = perAccountByDate.putIfAbsent(
        row.accountId,
        () => <String, BalanceSnapshotRow>{},
      );
      final existing = byDate[row.recordDate];
      if (existing == null ||
          row.updatedAt.compareTo(existing.updatedAt) >= 0) {
        byDate[row.recordDate] = row;
      }
    }

    final sortedByAccount = <String, List<BalanceSnapshotRow>>{};
    for (final entry in perAccountByDate.entries) {
      final rows = entry.value.values.toList()
        ..sort((a, b) => a.recordDate.compareTo(b.recordDate));
      sortedByAccount[entry.key] = rows;
    }

    return SnapshotIndex._(sortedByAccount, earliest);
  }

  final Map<String, List<BalanceSnapshotRow>> _byAccount;

  /// Earliest `recordDate` across all indexed snapshots, or `null` if empty.
  final String? earliestDate;

  /// Returns sorted ascending distinct snapshot dates within
  /// `[minDate, maxDate]` (inclusive when provided), optionally filtered to
  /// [accountIds].
  List<String> distinctDates({
    String? minDate,
    String? maxDate,
    Set<String>? accountIds,
  }) {
    final dates = <String>{};
    for (final entry in _byAccount.entries) {
      if (accountIds != null && !accountIds.contains(entry.key)) continue;
      for (final row in entry.value) {
        if (minDate != null && row.recordDate.compareTo(minDate) < 0) {
          continue;
        }
        if (maxDate != null && row.recordDate.compareTo(maxDate) > 0) {
          continue;
        }
        dates.add(row.recordDate);
      }
    }
    final sorted = dates.toList(growable: false)..sort();
    return sorted;
  }

  /// Returns the carried-forward balance in integer cents for [accountId] on
  /// [dateKey] (`recordDate <= dateKey`), or `0` if none exists.
  int effectiveBalanceOn(String accountId, String dateKey) {
    final rows = _byAccount[accountId];
    if (rows == null || rows.isEmpty) {
      return 0;
    }

    var low = 0;
    var high = rows.length - 1;
    var best = -1;
    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      if (rows[mid].recordDate.compareTo(dateKey) <= 0) {
        best = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return best >= 0 ? rows[best].balanceCents : 0;
  }

  /// Evaluates the full portfolio valuation on [dateKey] across [accounts].
  PortfolioValuation evaluateOn(
    String dateKey,
    List<AccountRow> accounts, {
    bool includeExcluded = false,
  }) {
    final parsed = _parseAccounts(accounts);
    return _evaluateParsed(
      dateKey,
      parsed,
      includeExcluded: includeExcluded,
    );
  }

  PortfolioValuation _evaluateParsed(
    String dateKey,
    List<_ParsedAccount> parsedAccounts, {
    bool includeExcluded = false,
  }) {
    var totalLiquidCents = 0;
    var totalInvestmentCents = 0;
    var totalLiabilityCents = 0;

    for (final item in parsedAccounts) {
      if (!includeExcluded && !item.row.includeInTotal) continue;
      final balance = effectiveBalanceOn(item.row.id, dateKey);
      switch (item.category) {
        case AssetCategory.liquid:
          totalLiquidCents += balance;
        case AssetCategory.investment:
          totalInvestmentCents += balance;
        case AssetCategory.liability:
          totalLiabilityCents += balance;
      }
    }

    final totalAssetCents = totalLiquidCents + totalInvestmentCents;
    final netWorthCents = totalAssetCents - totalLiabilityCents;
    final liquidNetWorthCents = totalLiquidCents - totalLiabilityCents;

    final double? debtRatio;
    if (totalAssetCents <= 0) {
      debtRatio = totalLiabilityCents > 0 ? null : 0.0;
    } else {
      debtRatio = totalLiabilityCents / totalAssetCents;
    }

    return PortfolioValuation(
      dateKey: dateKey,
      totalLiquidCents: totalLiquidCents,
      totalInvestmentCents: totalInvestmentCents,
      totalAssetCents: totalAssetCents,
      totalLiabilityCents: totalLiabilityCents,
      netWorthCents: netWorthCents,
      liquidNetWorthCents: liquidNetWorthCents,
      debtRatio: debtRatio,
    );
  }
}

/// Pure, deterministic carry-forward portfolio valuation and chart sampling
/// engine.
///
/// All monetary totals are computed strictly in integer cents (`int`). Callers
/// must pass `todayKey` explicitly; this service never reads `DateTime.now()`.
final class ValuationEngine {
  const ValuationEngine();

  /// Builds a reusable [SnapshotIndex] for batch evaluations over the same
  /// snapshot dataset.
  SnapshotIndex buildIndex(List<BalanceSnapshotRow> snapshots) =>
      SnapshotIndex.fromSnapshots(snapshots);

  /// Returns the effective balance in integer cents for [accountId] on
  /// [dateKey] by carrying forward the latest snapshot with
  /// `recordDate <= dateKey`, or `0` if none exists.
  int effectiveBalanceOn(
    String accountId,
    String dateKey,
    List<BalanceSnapshotRow> snapshots,
  ) {
    DateKey.parse(dateKey);
    BalanceSnapshotRow? latest;
    for (final row in snapshots) {
      if (row.accountId != accountId) continue;
      if (row.recordDate.compareTo(dateKey) > 0) continue;
      if (latest == null) {
        latest = row;
      } else {
        final dateCmp = row.recordDate.compareTo(latest.recordDate);
        if (dateCmp > 0 ||
            (dateCmp == 0 && row.updatedAt.compareTo(latest.updatedAt) >= 0)) {
          latest = row;
        }
      }
    }
    return latest?.balanceCents ?? 0;
  }

  /// Evaluates total assets, liabilities, net worth, liquid net worth, and
  /// debt ratio on [dateKey] across all [accounts] (including archived
  /// accounts so historical valuations remain immutable).
  PortfolioValuation evaluateOn(
    String dateKey,
    List<AccountRow> accounts,
    List<BalanceSnapshotRow> snapshots, {
    bool includeExcluded = false,
  }) {
    DateKey.parse(dateKey);
    final index = SnapshotIndex.fromSnapshots(snapshots);
    return index.evaluateOn(
      dateKey,
      accounts,
      includeExcluded: includeExcluded,
    );
  }

  /// Returns the earliest `recordDate` present in [snapshots], or `null` when
  /// [snapshots] is empty.
  String? earliestSnapshotDate(List<BalanceSnapshotRow> snapshots) {
    String? earliest;
    for (final row in snapshots) {
      if (earliest == null || row.recordDate.compareTo(earliest) < 0) {
        earliest = row.recordDate;
      }
    }
    return earliest;
  }

  /// Builds a sampled valuation trend series for [metric] over [range] up to
  /// [todayKey], starting no earlier than the user's earliest snapshot date.
  List<TrendPoint> buildTrendSeries({
    required TrendMetric metric,
    required TrendRange range,
    required String todayKey,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    bool includeExcluded = false,
  }) {
    final todayDt = DateKey.parse(todayKey);
    final index = SnapshotIndex.fromSnapshots(snapshots);
    final earliest = index.earliestDate;
    if (earliest == null || earliest.compareTo(todayKey) > 0) {
      return const [];
    }

    final earliestDt = DateKey.parse(earliest);
    final sampleDates = _sampleDateKeys(
      range: range,
      earliest: earliest,
      earliestDt: earliestDt,
      todayKey: todayKey,
      todayDt: todayDt,
    );

    final parsedAccounts = _parseAccounts(accounts);
    final points = <TrendPoint>[];
    int? previousValue;

    for (final dateKey in sampleDates) {
      final valuation = index._evaluateParsed(
        dateKey,
        parsedAccounts,
        includeExcluded: includeExcluded,
      );
      final valueCents = switch (metric) {
        TrendMetric.netWorth => valuation.netWorthCents,
        TrendMetric.totalAsset => valuation.totalAssetCents,
        TrendMetric.totalLiability => valuation.totalLiabilityCents,
      };
      points.add(
        TrendPoint(
          dateKey: dateKey,
          valueCents: valueCents,
          deltaFromPreviousCents:
              previousValue == null ? null : valueCents - previousValue,
        ),
      );
      previousValue = valueCents;
    }

    return points;
  }

  /// Builds monthly stacked asset composition (`liquid` vs `investment`) up to
  /// [maxMonths] most recent months ending at [todayKey], in chronological
  /// ascending order.
  List<MonthlyCategoryStackPoint> buildMonthlyCategoryEvolution({
    required String todayKey,
    required int maxMonths,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    bool includeExcluded = false,
  }) {
    final todayDt = DateKey.parse(todayKey);
    if (maxMonths <= 0) {
      return const [];
    }

    final index = SnapshotIndex.fromSnapshots(snapshots);
    final earliest = index.earliestDate;
    if (earliest == null || earliest.compareTo(todayKey) > 0) {
      return const [];
    }

    final earliestDt = DateKey.parse(earliest);
    final months = <(int year, int month)>[];
    var year = earliestDt.year;
    var month = earliestDt.month;
    while (year < todayDt.year ||
        (year == todayDt.year && month <= todayDt.month)) {
      months.add((year, month));
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }

    final sliced = months.length > maxMonths
        ? months.sublist(months.length - maxMonths)
        : months;

    final parsedAccounts = _parseAccounts(accounts);
    final points = <MonthlyCategoryStackPoint>[];

    for (final (y, m) in sliced) {
      final isCurrentMonth = y == todayDt.year && m == todayDt.month;
      final sampleDate = isCurrentMonth ? todayKey : DateKey.monthEnd(y, m);
      final valuation = index._evaluateParsed(
        sampleDate,
        parsedAccounts,
        includeExcluded: includeExcluded,
      );
      final monthKey =
          '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}';
      points.add(
        MonthlyCategoryStackPoint(
          monthKey: monthKey,
          liquidCents: valuation.totalLiquidCents,
          investmentCents: valuation.totalInvestmentCents,
          liabilityCents: valuation.totalLiabilityCents,
        ),
      );
    }

    return points;
  }

  /// Ranks accounts descending by balance on [dateKey], excluding accounts
  /// marked `includeInTotal == false`.
  ///
  /// - [TrendMetric.netWorth]: includes all included asset accounts plus
  ///   non-zero liability accounts (`balanceCents > 0`).
  /// - [TrendMetric.totalAsset]: includes only `liquid` and `investment`.
  /// - [TrendMetric.totalLiability]: includes only `liability` (`balanceCents > 0`).
  List<AccountBalanceRankItem> buildAccountRanking({
    required String dateKey,
    required TrendMetric scope,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    bool includeExcluded = false,
  }) {
    DateKey.parse(dateKey);
    final index = SnapshotIndex.fromSnapshots(snapshots);

    final candidates = <_RankCandidate>[];
    var totalCents = 0;

    for (final account in accounts) {
      if (!includeExcluded && !account.includeInTotal) continue;
      final category = AssetCategory.fromStorage(account.category);
      final matchesScope = switch (scope) {
        TrendMetric.netWorth => true,
        TrendMetric.totalAsset => category != AssetCategory.liability,
        TrendMetric.totalLiability => category == AssetCategory.liability,
      };
      if (!matchesScope) continue;

      final balance = index.effectiveBalanceOn(account.id, dateKey);
      if (category == AssetCategory.liability) {
        if (balance <= 0) continue;
      } else {
        if (account.isArchived && balance == 0) continue;
      }

      totalCents += balance;
      candidates.add(
        _RankCandidate(
          account: account,
          category: category,
          balanceCents: balance,
        ),
      );
    }

    candidates.sort((a, b) {
      final balanceCmp = b.balanceCents.compareTo(a.balanceCents);
      if (balanceCmp != 0) return balanceCmp;
      final sortCmp = a.account.sortOrder.compareTo(b.account.sortOrder);
      if (sortCmp != 0) return sortCmp;
      final nameCmp = a.account.name.compareTo(b.account.name);
      if (nameCmp != 0) return nameCmp;
      return a.account.id.compareTo(b.account.id);
    });

    return candidates
        .map(
          (c) => AccountBalanceRankItem(
            accountId: c.account.id,
            accountName: c.account.name,
            category: c.category,
            iconKey: c.account.iconKey,
            accentColor: c.account.accentColor,
            balanceCents: c.balanceCents,
            shareRatio: totalCents > 0 ? c.balanceCents / totalCents : 0.0,
            includeInTotal: c.account.includeInTotal,
          ),
        )
        .toList(growable: false);
  }

  /// Computes balance changes since the previous recorded snapshot date
  /// (`prevDate < latestDate`) and since either [periodStartDate] (when
  /// supplied, e.g., current pay cycle start) or calendar month-start
  /// (`prevMonthEnd`, or earliest snapshot date during the first tracked month).
  ///
  /// When [liquidOnly] is `true`, only `liquid` and `liability` accounts are
  /// considered (both for date selection and valuation deltas) so investment
  /// market swings do not contradict cashflow-based spending estimates.
  ///
  /// When [adjustments] are supplied, non-expense inflows strictly within each
  /// window `(startRefDate, endRefDate]` are subtracted from `deltaCents` so
  /// `-deltaCents` equals real spending after excluding income & investment
  /// transfers.
  ///
  /// Strictly operates in integer cents (`int`) and never calls `DateTime.now()`.
  /// Aggregates dated non-expense adjustments strictly inside the half-open
  /// window `(afterExclusive, upToInclusive]` using integer cents.
  static AdjustmentWindowSummary summarizeAdjustmentsInWindow(
    List<CycleAdjustmentRow> adjustments, {
    required String afterExclusive,
    required String upToInclusive,
  }) {
    var count = 0;
    var totalSalaryCents = 0;
    var totalOtherInflowCents = 0;
    var totalToInvestmentCents = 0;
    var totalFromInvestmentCents = 0;

    for (final adj in adjustments) {
      if (adj.recordDate.compareTo(afterExclusive) <= 0 ||
          adj.recordDate.compareTo(upToInclusive) > 0) {
        continue;
      }
      count += 1;
      switch (AdjustmentType.fromStorage(adj.type)) {
        case AdjustmentType.salary:
          totalSalaryCents += adj.amountCents;
        case AdjustmentType.otherInflow:
          totalOtherInflowCents += adj.amountCents;
        case AdjustmentType.toInvestment:
          totalToInvestmentCents += adj.amountCents;
        case AdjustmentType.fromInvestment:
          totalFromInvestmentCents += adj.amountCents;
      }
    }

    return AdjustmentWindowSummary(
      count: count,
      totalSalaryCents: totalSalaryCents,
      totalOtherInflowCents: totalOtherInflowCents,
      totalToInvestmentCents: totalToInvestmentCents,
      totalFromInvestmentCents: totalFromInvestmentCents,
    );
  }

  RecentBalanceComparison computeRecentComparison({
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    required String todayKey,
    bool includeExcluded = false,
    bool liquidOnly = false,
    String? periodStartDate,
    List<CycleAdjustmentRow> adjustments = const [],
  }) {
    DateKey.parse(todayKey);
    if (periodStartDate != null) {
      DateKey.parse(periodStartDate);
    }
    final isCycleScoped = periodStartDate != null;
    final parsedAccounts = _parseAccounts(accounts);
    final eligibleLiquidIds = liquidOnly
        ? <String>{
            for (final item in parsedAccounts)
              if ((includeExcluded || item.row.includeInTotal) &&
                  (item.category == AssetCategory.liquid ||
                      item.category == AssetCategory.liability))
                item.row.id,
          }
        : null;

    final eligibleDatesSet = <String>{};
    for (final row in snapshots) {
      if (row.recordDate.compareTo(todayKey) > 0) continue;
      if (eligibleLiquidIds != null &&
          !eligibleLiquidIds.contains(row.accountId)) {
        continue;
      }
      eligibleDatesSet.add(row.recordDate);
    }
    if (eligibleDatesSet.isEmpty) {
      return RecentBalanceComparison(
        isCycleScoped: isCycleScoped,
        isLiquidOnly: liquidOnly,
      );
    }

    final eligibleDates = eligibleDatesSet.toList()..sort();
    final latestDate = eligibleDates.last;
    final index = SnapshotIndex.fromSnapshots(snapshots);

    int evalMetric(String dateKey) {
      final val = index._evaluateParsed(
        dateKey,
        parsedAccounts,
        includeExcluded: includeExcluded,
      );
      return liquidOnly ? val.liquidNetWorthCents : val.netWorthCents;
    }

    final endValueCents = evalMetric(latestDate);

    BalanceComparisonPeriod? sinceLastRecord;
    if (eligibleDates.length >= 2) {
      final prevDate = eligibleDates[eligibleDates.length - 2];
      final startValueCents = evalMetric(prevDate);
      final elapsedDays = DateKey.daysBetween(prevDate, latestDate);
      final adjSummary = summarizeAdjustmentsInWindow(
        adjustments,
        afterExclusive: prevDate,
        upToInclusive: latestDate,
      );
      final excludedCents = adjSummary.netExcludedInflowCents;
      final deltaCents = (endValueCents - startValueCents) - excludedCents;
      sinceLastRecord = BalanceComparisonPeriod(
        startRefDate: prevDate,
        endRefDate: latestDate,
        elapsedDays: elapsedDays,
        startNetWorthCents: startValueCents,
        endNetWorthCents: endValueCents,
        deltaCents: deltaCents,
        dailyAverageDeltaCents: deltaCents ~/ elapsedDays,
        excludedInflowCents: excludedCents,
        adjustmentCount: adjSummary.count,
      );
    }

    BalanceComparisonPeriod? sinceMonthStart;
    if (periodStartDate != null) {
      final inPeriodDates = eligibleDates
          .where((d) => d.compareTo(periodStartDate) >= 0)
          .toList(growable: false);
      final hasPrePeriod =
          eligibleDates.any((d) => d.compareTo(periodStartDate) < 0);
      String? startRef;
      var isFallback = false;
      if (inPeriodDates.isNotEmpty && hasPrePeriod) {
        startRef = DateKey.addDays(periodStartDate, -1);
        isFallback = false;
      } else if (inPeriodDates.length >= 2) {
        startRef = inPeriodDates.first;
        isFallback = true;
      }
      if (startRef != null) {
        final endRef = inPeriodDates.last;
        final startValueCents = evalMetric(startRef);
        final elapsedDays = DateKey.daysBetween(startRef, endRef);
        final adjSummary = summarizeAdjustmentsInWindow(
          adjustments,
          afterExclusive: startRef,
          upToInclusive: endRef,
        );
        final excludedCents = adjSummary.netExcludedInflowCents;
        final deltaCents = (endValueCents - startValueCents) - excludedCents;
        sinceMonthStart = BalanceComparisonPeriod(
          startRefDate: startRef,
          endRefDate: endRef,
          elapsedDays: elapsedDays,
          startNetWorthCents: startValueCents,
          endNetWorthCents: endValueCents,
          deltaCents: deltaCents,
          dailyAverageDeltaCents: deltaCents ~/ elapsedDays,
          excludedInflowCents: excludedCents,
          adjustmentCount: adjSummary.count,
          isFirstMonthFallback: isFallback,
        );
      }
    } else {
      final latestDt = DateKey.parse(latestDate);
      final prevMonthEnd = DateKey.addDays(
        DateKey.format(DateTime(latestDt.year, latestDt.month, 1)),
        -1,
      );
      final earliestDate = eligibleDates.first;
      final String? monthStartRef;
      final bool isFirstMonthFallback;
      if (earliestDate.compareTo(prevMonthEnd) <= 0) {
        monthStartRef = prevMonthEnd;
        isFirstMonthFallback = false;
      } else if (earliestDate.compareTo(latestDate) < 0) {
        monthStartRef = earliestDate;
        isFirstMonthFallback = true;
      } else {
        monthStartRef = null;
        isFirstMonthFallback = false;
      }

      if (monthStartRef != null) {
        final startValueCents = evalMetric(monthStartRef);
        final elapsedDays = DateKey.daysBetween(monthStartRef, latestDate);
        final adjSummary = summarizeAdjustmentsInWindow(
          adjustments,
          afterExclusive: monthStartRef,
          upToInclusive: latestDate,
        );
        final excludedCents = adjSummary.netExcludedInflowCents;
        final deltaCents = (endValueCents - startValueCents) - excludedCents;
        sinceMonthStart = BalanceComparisonPeriod(
          startRefDate: monthStartRef,
          endRefDate: latestDate,
          elapsedDays: elapsedDays,
          startNetWorthCents: startValueCents,
          endNetWorthCents: endValueCents,
          deltaCents: deltaCents,
          dailyAverageDeltaCents: deltaCents ~/ elapsedDays,
          excludedInflowCents: excludedCents,
          adjustmentCount: adjSummary.count,
          isFirstMonthFallback: isFirstMonthFallback,
        );
      }
    }

    return RecentBalanceComparison(
      latestDateKey: latestDate,
      sinceLastRecord: sinceLastRecord,
      sinceMonthStart: sinceMonthStart,
      isCycleScoped: isCycleScoped,
      isLiquidOnly: liquidOnly,
    );
  }

  static List<String> _sampleDateKeys({
    required TrendRange range,
    required String earliest,
    required DateTime earliestDt,
    required String todayKey,
    required DateTime todayDt,
  }) {
    switch (range) {
      case TrendRange.days7:
        final windowStart = DateKey.addDays(todayKey, -6);
        final start =
            earliest.compareTo(windowStart) > 0 ? earliest : windowStart;
        return _dailyRange(start, todayKey);

      case TrendRange.days30:
        final windowStart = DateKey.addDays(todayKey, -29);
        final start =
            earliest.compareTo(windowStart) > 0 ? earliest : windowStart;
        return _dailyRange(start, todayKey);

      case TrendRange.monthly:
        final dates = <String>[];
        var year = earliestDt.year;
        var month = earliestDt.month;
        while (year < todayDt.year ||
            (year == todayDt.year && month <= todayDt.month)) {
          final isCurrentMonth =
              year == todayDt.year && month == todayDt.month;
          dates.add(isCurrentMonth ? todayKey : DateKey.monthEnd(year, month));
          month++;
          if (month > 12) {
            month = 1;
            year++;
          }
        }
        return dates;

      case TrendRange.yearly:
        final dates = <String>[];
        for (var year = earliestDt.year; year <= todayDt.year; year++) {
          dates.add(year == todayDt.year ? todayKey : DateKey.monthEnd(year, 12));
        }
        return dates;

      case TrendRange.all:
        final spanDays = _calendarDaysBetween(earliestDt, todayDt);
        if (spanDays <= 90) {
          return _dailyRange(earliest, todayKey);
        }
        if (spanDays <= 365) {
          final dates = <String>[earliest];
          var current = DateKey.addDays(earliest, 7);
          while (current.compareTo(todayKey) < 0) {
            dates.add(current);
            current = DateKey.addDays(current, 7);
          }
          if (dates.last != todayKey) {
            dates.add(todayKey);
          }
          return dates;
        }
        final dates = <String>[earliest];
        var year = earliestDt.year;
        var month = earliestDt.month;
        while (year < todayDt.year ||
            (year == todayDt.year && month <= todayDt.month)) {
          final monthEnd = DateKey.monthEnd(year, month);
          if (monthEnd.compareTo(earliest) > 0 &&
              monthEnd.compareTo(todayKey) < 0) {
            dates.add(monthEnd);
          }
          month++;
          if (month > 12) {
            month = 1;
            year++;
          }
        }
        if (dates.last != todayKey) {
          dates.add(todayKey);
        }
        return dates;
    }
  }

  static List<String> _dailyRange(String startKey, String endKey) {
    final startDt = DateKey.parse(startKey);
    final endDt = DateKey.parse(endKey);
    final totalDays = _calendarDaysBetween(startDt, endDt);
    return List<String>.generate(
      totalDays + 1,
      (i) => DateKey.format(DateTime(startDt.year, startDt.month, startDt.day + i)),
      growable: false,
    );
  }

  static int _calendarDaysBetween(DateTime start, DateTime end) {
    final startUtc = DateTime.utc(start.year, start.month, start.day);
    final endUtc = DateTime.utc(end.year, end.month, end.day);
    return endUtc.difference(startUtc).inDays;
  }
}

final class _ParsedAccount {
  const _ParsedAccount(this.row, this.category);

  final AccountRow row;
  final AssetCategory category;
}

final class _RankCandidate {
  const _RankCandidate({
    required this.account,
    required this.category,
    required this.balanceCents,
  });

  final AccountRow account;
  final AssetCategory category;
  final int balanceCents;
}

List<_ParsedAccount> _parseAccounts(List<AccountRow> accounts) => accounts
    .map((a) => _ParsedAccount(a, AssetCategory.fromStorage(a.category)))
    .toList(growable: false);
