import 'dart:math' as math;

import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/monthly_summary_service.dart';
import 'package:clear_asset/domain/services/payday_expense_service.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:drift/drift.dart' show CustomExpression, OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Selected valuation metric in [TrendStructureTab].
class SelectedTrendMetricNotifier extends Notifier<TrendMetric> {
  @override
  TrendMetric build() => TrendMetric.netWorth;

  void select(TrendMetric metric) {
    state = metric;
  }
}

final selectedTrendMetricProvider =
    NotifierProvider<SelectedTrendMetricNotifier, TrendMetric>(
  SelectedTrendMetricNotifier.new,
);

/// Selected time window in [TrendStructureTab].
class SelectedTrendRangeNotifier extends Notifier<TrendRange> {
  @override
  TrendRange build() => TrendRange.days30;

  void select(TrendRange range) {
    state = range;
  }
}

final selectedTrendRangeProvider =
    NotifierProvider<SelectedTrendRangeNotifier, TrendRange>(
  SelectedTrendRangeNotifier.new,
);

/// Optional analytics-only toggle shared across Trends & Summary to temporarily
/// include accounts marked `includeInTotal == false` without altering Home.
class IncludeExcludedAccountsNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() {
    state = !state;
  }

  void set(bool value) {
    state = value;
  }
}

final includeExcludedAccountsProvider =
    NotifierProvider<IncludeExcludedAccountsNotifier, bool>(
  IncludeExcludedAccountsNotifier.new,
);

/// Whether at least one account currently has `includeInTotal == false`.
final hasExcludedAccountsProvider = Provider<bool>((ref) {
  final accounts = ref.watch(allAccountsProvider).value;
  if (accounts == null) return false;
  return accounts.any((a) => !a.includeInTotal);
});

/// Selected period granularity in Summary tab (`按月` vs `按年`).
enum SummaryPeriodMode {
  monthly('按月'),
  yearly('按年');

  const SummaryPeriodMode(this.displayName);
  final String displayName;
}

class SummaryPeriodModeNotifier extends Notifier<SummaryPeriodMode> {
  @override
  SummaryPeriodMode build() => SummaryPeriodMode.monthly;

  void select(SummaryPeriodMode mode) {
    state = mode;
  }
}

final summaryPeriodModeProvider =
    NotifierProvider<SummaryPeriodModeNotifier, SummaryPeriodMode>(
  SummaryPeriodModeNotifier.new,
);

/// Selected year/month in [MonthlySummaryTab], defaulting to [todayKeyProvider]'s month.
class SelectedMonthNotifier extends Notifier<({int year, int month})> {
  @override
  ({int year, int month}) build() {
    final today = DateKey.parse(ref.watch(todayKeyProvider));
    return (year: today.year, month: today.month);
  }

  void goPrevious() {
    var y = state.year;
    var m = state.month - 1;
    if (m < 1) {
      m = 12;
      y--;
    }
    state = (year: y, month: m);
  }

  void goNext(String todayKey) {
    final today = DateKey.parse(todayKey);
    if (isAtCurrentMonth(today)) return;
    var y = state.year;
    var m = state.month + 1;
    if (m > 12) {
      m = 1;
      y++;
    }
    if (y > today.year || (y == today.year && m > today.month)) {
      return;
    }
    state = (year: y, month: m);
  }

  bool isAtCurrentMonth(DateTime today) {
    return state.year > today.year ||
        (state.year == today.year && state.month >= today.month);
  }

  void select(int year, int month) {
    state = (year: year, month: month);
  }
}

final selectedMonthProvider =
    NotifierProvider<SelectedMonthNotifier, ({int year, int month})>(
  SelectedMonthNotifier.new,
);

/// Selected year in yearly summary mode, defaulting to [todayKeyProvider]'s year.
class SelectedYearNotifier extends Notifier<int> {
  @override
  int build() {
    return DateKey.parse(ref.watch(todayKeyProvider)).year;
  }

  void goPrevious() {
    state = state - 1;
  }

  void goNext(String todayKey) {
    final todayYear = DateKey.parse(todayKey).year;
    if (state >= todayYear) return;
    state = state + 1;
  }

  void select(int year) {
    state = year;
  }
}

final selectedYearProvider =
    NotifierProvider<SelectedYearNotifier, int>(SelectedYearNotifier.new);

/// Selected `YYYY-MM` cycle key in [PaydayExpenseTab]. `null` tracks the
/// current active pay cycle for [todayKeyProvider].
class SelectedCycleKeyNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? cycleKey) {
    state = cycleKey;
  }
}

final selectedCycleKeyProvider =
    NotifierProvider<SelectedCycleKeyNotifier, String?>(
  SelectedCycleKeyNotifier.new,
);

final monthlySummaryServiceProvider = Provider<MonthlySummaryService>((ref) {
  return MonthlySummaryService(
    valuationEngine: ref.watch(valuationEngineProvider),
  );
});

final paydayExpenseServiceProvider = Provider<PaydayExpenseService>((ref) {
  return PaydayExpenseService(
    valuationEngine: ref.watch(valuationEngineProvider),
  );
});

final paydayConfigProvider = StreamProvider<PaydayConfig>((ref) {
  return ref.watch(payCycleRepositoryProvider).watchConfig();
});

final allPayCyclesProvider = StreamProvider<List<PayCycleRow>>((ref) {
  return ref.watch(payCycleRepositoryProvider).watchAllCycles();
});

final allCycleAdjustmentsProvider =
    StreamProvider<List<CycleAdjustmentRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.cycleAdjustments)
        ..orderBy([
          (t) => OrderingTerm.asc(t.recordDate),
          (t) => OrderingTerm.asc(t.createdAt),
          (_) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
        ]))
      .watch();
});

AsyncValue<R> _combine2<A, B, R>(
  AsyncValue<A> a,
  AsyncValue<B> b,
  R Function(A a, B b) combine,
) {
  if (a.hasError) return AsyncValue.error(a.error!, a.stackTrace!);
  if (b.hasError) return AsyncValue.error(b.error!, b.stackTrace!);
  final aVal = a.value;
  final bVal = b.value;
  if (aVal == null || bVal == null) return const AsyncValue.loading();
  return AsyncValue.data(combine(aVal, bVal));
}

final trendPortfolioValuationProvider =
    Provider<AsyncValue<PortfolioValuation>>((ref) {
  final accountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final engine = ref.watch(valuationEngineProvider);
  final todayKey = ref.watch(todayKeyProvider);
  final includeExcluded = ref.watch(includeExcludedAccountsProvider);

  return _combine2(
    accountsAsync,
    snapshotsAsync,
    (accounts, snapshots) => engine.evaluateOn(
      todayKey,
      accounts,
      snapshots,
      includeExcluded: includeExcluded,
    ),
  );
});

final trendSeriesProvider = Provider<AsyncValue<List<TrendPoint>>>((ref) {
  final accountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final engine = ref.watch(valuationEngineProvider);
  final todayKey = ref.watch(todayKeyProvider);
  final metric = ref.watch(selectedTrendMetricProvider);
  final range = ref.watch(selectedTrendRangeProvider);
  final includeExcluded = ref.watch(includeExcludedAccountsProvider);

  return _combine2(
    accountsAsync,
    snapshotsAsync,
    (accounts, snapshots) => engine.buildTrendSeries(
      metric: metric,
      range: range,
      todayKey: todayKey,
      accounts: accounts,
      snapshots: snapshots,
      includeExcluded: includeExcluded,
    ),
  );
});

final monthlyCategoryEvolutionProvider =
    Provider<AsyncValue<List<MonthlyCategoryStackPoint>>>((ref) {
  final accountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final engine = ref.watch(valuationEngineProvider);
  final todayKey = ref.watch(todayKeyProvider);
  final includeExcluded = ref.watch(includeExcludedAccountsProvider);

  return _combine2(
    accountsAsync,
    snapshotsAsync,
    (accounts, snapshots) => engine.buildMonthlyCategoryEvolution(
      todayKey: todayKey,
      maxMonths: 12,
      accounts: accounts,
      snapshots: snapshots,
      includeExcluded: includeExcluded,
    ),
  );
});

final accountRankingProvider =
    Provider<AsyncValue<List<AccountBalanceRankItem>>>((ref) {
  final accountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final engine = ref.watch(valuationEngineProvider);
  final todayKey = ref.watch(todayKeyProvider);
  final metric = ref.watch(selectedTrendMetricProvider);
  final includeExcluded = ref.watch(includeExcludedAccountsProvider);

  return _combine2(
    accountsAsync,
    snapshotsAsync,
    (accounts, snapshots) => engine.buildAccountRanking(
      dateKey: todayKey,
      scope: metric,
      accounts: accounts,
      snapshots: snapshots,
      includeExcluded: includeExcluded,
    ),
  );
});

final monthlySummaryProvider = Provider<AsyncValue<MonthlySummary>>((ref) {
  final accountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final service = ref.watch(monthlySummaryServiceProvider);
  final todayKey = ref.watch(todayKeyProvider);
  final selected = ref.watch(selectedMonthProvider);
  final includeExcluded = ref.watch(includeExcludedAccountsProvider);
  final todayDt = DateKey.parse(todayKey);

  // Clamp against future months if todayKey shifts in tests.
  final isFuture = selected.year > todayDt.year ||
      (selected.year == todayDt.year && selected.month > todayDt.month);
  final effectiveYear = isFuture ? todayDt.year : selected.year;
  final effectiveMonth = isFuture ? todayDt.month : selected.month;

  return _combine2(
    accountsAsync,
    snapshotsAsync,
    (accounts, snapshots) => service.buildSummary(
      year: effectiveYear,
      month: effectiveMonth,
      todayKey: todayKey,
      accounts: accounts,
      snapshots: snapshots,
      includeExcluded: includeExcluded,
    ),
  );
});

final yearlySummaryProvider = Provider<AsyncValue<YearlySummary>>((ref) {
  final accountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final service = ref.watch(monthlySummaryServiceProvider);
  final todayKey = ref.watch(todayKeyProvider);
  final selectedYear = ref.watch(selectedYearProvider);
  final includeExcluded = ref.watch(includeExcludedAccountsProvider);
  final todayYear = DateKey.parse(todayKey).year;
  final effectiveYear = selectedYear > todayYear ? todayYear : selectedYear;

  return _combine2(
    accountsAsync,
    snapshotsAsync,
    (accounts, snapshots) => service.buildYearlySummary(
      year: effectiveYear,
      todayKey: todayKey,
      accounts: accounts,
      snapshots: snapshots,
      includeExcluded: includeExcluded,
    ),
  );
});

/// Computes safe non-degenerate `minY < maxY` bounds for `fl_chart`.
({double minY, double maxY}) computeSafeYBounds(
  Iterable<double> values, {
  bool includeZero = false,
}) {
  final list = values.toList(growable: false);
  if (list.isEmpty) {
    return (minY: 0.0, maxY: 100.0);
  }

  var minVal = list.first;
  var maxVal = list.first;
  for (final v in list) {
    if (v < minVal) minVal = v;
    if (v > maxVal) maxVal = v;
  }
  if (includeZero) {
    if (0.0 < minVal) minVal = 0.0;
    if (0.0 > maxVal) maxVal = 0.0;
  }

  if ((maxVal - minVal).abs() < 1e-6) {
    if (includeZero && minVal == 0.0) {
      return (minY: 0.0, maxY: 100.0);
    }
    final pad = minVal == 0.0 ? 100.0 : math.max(100.0, minVal.abs() * 0.1);
    return (minY: minVal - pad, maxY: maxVal + pad);
  }

  final span = maxVal - minVal;
  final pad = span * 0.12;
  final minY = (includeZero && minVal >= 0.0) ? 0.0 : minVal - pad;
  final maxY = maxVal + pad;
  return (minY: minY, maxY: maxY);
}

/// Formats a yuan value compactly for chart Y-axes, returning `'••••••'` when [masked].
String formatCompactAxisYuan(double yuan, {required bool masked}) {
  if (masked) return '••••••';
  final sign = yuan < 0 ? '-' : '';
  final abs = yuan.abs();
  if (abs >= 1e8) {
    return '$sign¥${(abs / 1e8).toStringAsFixed(1)}亿';
  }
  if (abs >= 10000) {
    return '$sign¥${(abs / 10000).toStringAsFixed(1)}万';
  }
  if (abs >= 1000) {
    return '$sign¥${(abs / 1000).toStringAsFixed(1)}k';
  }
  return '$sign¥${abs.toStringAsFixed(0)}';
}

/// Offsets a `YYYY-MM` cycle key by [deltaMonths].
String offsetCycleKey(String cycleKey, int deltaMonths) {
  final parts = cycleKey.split('-');
  final year = int.parse(parts[0]);
  final month = int.parse(parts[1]);
  final total = (year * 12 + (month - 1)) + deltaMonths;
  final nextYear = total ~/ 12;
  final nextMonth = (total % 12) + 1;
  return '${nextYear.toString().padLeft(4, '0')}-'
      '${nextMonth.toString().padLeft(2, '0')}';
}

/// Resolves the active `YYYY-MM` cycle key covering [todayKey].
String resolveCurrentCycleKey({
  required String todayKey,
  required PaydayConfig config,
  required List<PayCycleRow> existingCycles,
  required PaydayExpenseService service,
}) {
  for (final cycle in existingCycles) {
    if (!DateKey.isAfter(cycle.startDate, todayKey) &&
        !DateKey.isAfter(todayKey, cycle.endDate)) {
      return cycle.cycleKey;
    }
  }

  final todayDt = DateKey.parse(todayKey);
  final thisMonthKey =
      '${todayDt.year.toString().padLeft(4, '0')}-${todayDt.month.toString().padLeft(2, '0')}';

  // Check next month first in case weekend-to-Friday shift pulls next month's
  // payday (e.g., 1st falling on Sat/Sun) into the current calendar month.
  final nextMonthKey = offsetCycleKey(thisMonthKey, 1);
  final nextParts = nextMonthKey.split('-');
  final nextScheduledStart = service.computeScheduledStartDate(
    year: int.parse(nextParts[0]),
    month: int.parse(nextParts[1]),
    config: config,
  );
  if (!DateKey.isAfter(nextScheduledStart, todayKey)) {
    return nextMonthKey;
  }

  final scheduledStart = service.computeScheduledStartDate(
    year: todayDt.year,
    month: todayDt.month,
    config: config,
  );
  if (!DateKey.isAfter(scheduledStart, todayKey)) {
    return thisMonthKey;
  }
  return offsetCycleKey(thisMonthKey, -1);
}

/// Ensures the current cycle and up to 5 preceding cycles back to
/// [earliestSnapshotDate] exist in SQLite in chronological order.
Future<void> ensureRecentPayCycles({
  required String todayKey,
  required PaydayConfig config,
  required List<PayCycleRow> existingCycles,
  required String? earliestSnapshotDate,
  required PayCycleRepository repo,
  required PaydayExpenseService service,
}) async {
  if (!config.paydayEnabled) return;

  final currentKey = resolveCurrentCycleKey(
    todayKey: todayKey,
    config: config,
    existingCycles: existingCycles,
    service: service,
  );

  final keysToEnsure = <String>[currentKey];
  if (earliestSnapshotDate != null) {
    final earliestDt = DateKey.parse(earliestSnapshotDate);
    final earliestMonthKey =
        '${earliestDt.year.toString().padLeft(4, '0')}-${earliestDt.month.toString().padLeft(2, '0')}';
    var cursor = offsetCycleKey(currentKey, -1);
    while (keysToEnsure.length < 6 && cursor.compareTo(earliestMonthKey) >= 0) {
      keysToEnsure.add(cursor);
      cursor = offsetCycleKey(cursor, -1);
    }
  }

  // Ensure oldest-to-newest so previous-cycle anchoring stays contiguous.
  for (final key in keysToEnsure.reversed) {
    try {
      await service.ensureCycleExists(
        cycleKey: key,
        config: config,
        repo: repo,
      );
    } on StateError {
      if (key == currentKey) {
        rethrow;
      }
      // Ignore if frozen neighbor bounds leave 0 days for a synthetic bridge.
    }
  }
}
