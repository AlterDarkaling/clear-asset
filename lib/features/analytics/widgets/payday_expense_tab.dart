import 'dart:math' as math;

import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/payday_expense_service.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tab 3 of Analytics Center: Dated income-exclusion real expense estimator.
class PaydayExpenseTab extends ConsumerStatefulWidget {
  const PaydayExpenseTab({super.key});

  @override
  ConsumerState<PaydayExpenseTab> createState() => _PaydayExpenseTabState();
}

class _PaydayExpenseTabState extends ConsumerState<PaydayExpenseTab> {
  final ScrollController _scrollController = ScrollController();
  bool? _lastPaydayEnabled;
  bool _syncingCycles = false;
  bool _mutatingAdjustment = false;
  String? _lastSyncedSignature;
  Object? _cycleSyncError;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _resetScrollIfModeChanged(bool paydayEnabled) {
    final prev = _lastPaydayEnabled;
    _lastPaydayEnabled = paydayEnabled;
    if (prev != null && prev != paydayEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    }
  }

  void _retryCycleSync() {
    setState(() {
      _lastSyncedSignature = null;
      _cycleSyncError = null;
    });
  }

  void _scheduleEnsureCycles({
    required PaydayConfig config,
    required List<PayCycleRow> cycles,
    required List<BalanceSnapshotRow> snapshots,
    required String todayKey,
  }) {
    if (!config.paydayEnabled || _syncingCycles) return;
    final service = ref.read(paydayExpenseServiceProvider);
    final String currentKey;
    try {
      currentKey = resolveCurrentCycleKey(
        todayKey: todayKey,
        config: config,
        existingCycles: cycles,
        service: service,
      );
    } on Object catch (error) {
      if (_cycleSyncError?.toString() != error.toString()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _cycleSyncError = error);
          }
        });
      }
      return;
    }
    final hasCurrent = cycles.any((c) => c.cycleKey == currentKey);
    final earliest =
        ref.read(valuationEngineProvider).earliestSnapshotDate(snapshots);
    final signature = '$todayKey|$currentKey|${config.paydayDay}|'
        '${config.isLastDay}|${config.shiftWeekendToFriday}|$earliest';
    if (hasCurrent || _lastSyncedSignature == signature) {
      return;
    }

    final repo = ref.read(payCycleRepositoryProvider);
    _syncingCycles = true;
    _lastSyncedSignature = signature;
    _cycleSyncError = null;
    Future.microtask(() async {
      try {
        await ensureRecentPayCycles(
          todayKey: todayKey,
          config: config,
          existingCycles: cycles,
          earliestSnapshotDate: earliest,
          repo: repo,
          service: service,
        );
        if (mounted) {
          setState(() {
            _syncingCycles = false;
            _cycleSyncError = null;
          });
        }
      } on Object catch (error) {
        if (mounted) {
          setState(() {
            _syncingCycles = false;
            _cycleSyncError = error;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(paydayConfigProvider);
    final cyclesAsync = ref.watch(allPayCyclesProvider);
    final adjustmentsAsync = ref.watch(allCycleAdjustmentsProvider);
    final accountsAsync = ref.watch(allAccountsProvider);
    final snapshotsAsync = ref.watch(allSnapshotsProvider);
    final todayKey = ref.watch(todayKeyProvider);
    final masked = ref.watch(amountMaskedProvider);
    final selectedCycleKey = ref.watch(selectedCycleKeyProvider);

    for (final a in [
      configAsync,
      cyclesAsync,
      adjustmentsAsync,
      accountsAsync,
      snapshotsAsync,
    ]) {
      if (a.hasError) {
        return Center(child: Text('加载失败: ${a.error}'));
      }
    }

    final config = configAsync.value;
    final cycles = cyclesAsync.value;
    final adjustments = adjustmentsAsync.value;
    final accounts = accountsAsync.value;
    final snapshots = snapshotsAsync.value;

    if (config == null ||
        cycles == null ||
        adjustments == null ||
        accounts == null ||
        snapshots == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final bottomPad = 112 + MediaQuery.paddingOf(context).bottom;
    _resetScrollIfModeChanged(config.paydayEnabled);

    if (!config.paydayEnabled) {
      final recentComparison =
          ref.read(valuationEngineProvider).computeRecentComparison(
                accounts: accounts,
                snapshots: snapshots,
                todayKey: todayKey,
                liquidOnly: true,
                adjustments: adjustments,
              );
      final recentAdjustmentsDesc = adjustments.reversed.toList(growable: false);
      return ListView(
        key: const Key('payday_expense_list'),
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
        children: [
          if (!recentComparison.isEmpty || adjustments.isNotEmpty) ...[
            _QuickSpendingOverviewCard(
              comparison: recentComparison,
              masked: masked,
              onAddExclusion: () => _openAddAdjustmentSheet(
                todayKey: todayKey,
                initialDateKey: recentComparison.latestDateKey ?? todayKey,
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (recentAdjustmentsDesc.isNotEmpty) ...[
            _CycleAdjustmentsCard(
              title: '已登记排除记录',
              adjustments: recentAdjustmentsDesc,
              masked: masked,
              onAdd: () => _openAddAdjustmentSheet(
                todayKey: todayKey,
                initialDateKey: recentComparison.latestDateKey ?? todayKey,
              ),
              onDelete: _deleteAdjustment,
            ),
            const SizedBox(height: 16),
          ],
          _PaydayOnboardingCard(
            initialConfig: config,
            onEnable: (newConfig) async {
              final repo = ref.read(payCycleRepositoryProvider);
              final service = ref.read(paydayExpenseServiceProvider);
              final cycleNotifier = ref.read(selectedCycleKeyProvider.notifier);
              final earliest = ref
                  .read(valuationEngineProvider)
                  .earliestSnapshotDate(snapshots);
              await repo.saveConfig(newConfig);
              await ensureRecentPayCycles(
                todayKey: todayKey,
                config: newConfig,
                existingCycles: cycles,
                earliestSnapshotDate: earliest,
                repo: repo,
                service: service,
              );
              if (!mounted) return;
              cycleNotifier.select(null);
            },
          ),
        ],
      );
    }

    _scheduleEnsureCycles(
      config: config,
      cycles: cycles,
      snapshots: snapshots,
      todayKey: todayKey,
    );

    final service = ref.read(paydayExpenseServiceProvider);
    String? currentCycleKey;
    Object? resolveError = _cycleSyncError;
    try {
      currentCycleKey = resolveCurrentCycleKey(
        todayKey: todayKey,
        config: config,
        existingCycles: cycles,
        service: service,
      );
    } on Object catch (error) {
      resolveError = error;
    }

    final targetKey = selectedCycleKey ?? currentCycleKey;
    PayCycleRow? foundCycle = targetKey == null
        ? null
        : cycles.cast<PayCycleRow?>().firstWhere(
              (c) => c!.cycleKey == targetKey,
              orElse: () => null,
            );

    if (foundCycle == null) {
      if (selectedCycleKey != null && currentCycleKey != null) {
        foundCycle = cycles.cast<PayCycleRow?>().firstWhere(
              (c) => c!.cycleKey == currentCycleKey,
              orElse: () => null,
            );
        final cycleNotifier = ref.read(selectedCycleKeyProvider.notifier);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            cycleNotifier.select(null);
          }
        });
      }
      if (foundCycle == null && cycles.isNotEmpty) {
        final eligible = cycles
            .where((c) => !DateKey.isAfter(c.startDate, todayKey))
            .toList(growable: false);
        foundCycle = eligible.isNotEmpty ? eligible.last : null;
      }
    }

    final currentCycle = currentCycleKey == null
        ? null
        : cycles.cast<PayCycleRow?>().firstWhere(
              (c) => c!.cycleKey == currentCycleKey,
              orElse: () => null,
            );
    final recentComparison =
        ref.read(valuationEngineProvider).computeRecentComparison(
              accounts: accounts,
              snapshots: snapshots,
              todayKey: todayKey,
              liquidOnly: true,
              periodStartDate: currentCycle?.startDate,
              adjustments: adjustments,
            );

    if (foundCycle == null) {
      if (_syncingCycles && resolveError == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return ListView(
        key: const Key('payday_expense_list'),
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
        children: [
          if (!recentComparison.isEmpty) ...[
            _QuickSpendingOverviewCard(
              comparison: recentComparison,
              masked: masked,
              onAddExclusion: () => _openAddAdjustmentSheet(
                todayKey: todayKey,
                initialDateKey: recentComparison.latestDateKey ?? todayKey,
              ),
            ),
            const SizedBox(height: 16),
          ],
          _CycleSyncErrorCard(
            error: resolveError,
            onRetry: _retryCycleSync,
          ),
        ],
      );
    }

    final activeCycle = foundCycle;
    final hasCurrent = currentCycleKey != null &&
        cycles.any((c) => c.cycleKey == currentCycleKey);

    final report = service.evaluateCycle(
      cycle: activeCycle,
      todayKey: todayKey,
      accounts: accounts,
      snapshots: snapshots,
      adjustments: adjustments,
    );
    final cycleAdjustments =
        PaydayExpenseService.adjustmentsInCycle(adjustments, activeCycle)
            .reversed
            .toList(growable: false);
    final recentReports = service.evaluateRecentCycles(
      cycles: cycles,
      todayKey: todayKey,
      accounts: accounts,
      snapshots: snapshots,
      adjustments: adjustments,
      maxCycles: 6,
    );
    final canGoNext = currentCycleKey != null &&
        activeCycle.cycleKey.compareTo(currentCycleKey) < 0 &&
        (hasCurrent ||
            cycles.any(
              (c) =>
                  c.cycleKey.compareTo(activeCycle.cycleKey) > 0 &&
                  !DateKey.isAfter(c.startDate, todayKey),
            ));

    final defaultAddDate = _defaultDateForCycle(activeCycle, todayKey);

    return ListView(
      key: const Key('payday_expense_list'),
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
      children: [
        if (resolveError != null && !hasCurrent) ...[
          _CycleSyncErrorCard(
            error: resolveError,
            onRetry: _retryCycleSync,
            compact: true,
          ),
          const SizedBox(height: 12),
        ],
        _CycleNavigator(
          cycle: activeCycle,
          isInProgress: report.isInProgress,
          remainingDays: report.remainingDays,
          canGoNext: canGoNext,
          onPrev: () => _switchToPreviousCycle(
            activeCycle.cycleKey,
            config: config,
          ),
          onNext: canGoNext
              ? () {
                  final nextKey = offsetCycleKey(activeCycle.cycleKey, 1);
                  ref.read(selectedCycleKeyProvider.notifier).select(
                        nextKey == currentCycleKey ? null : nextKey,
                      );
                }
              : null,
          onEditStartDate: () => _pickStartDateOverride(
            activeCycle,
            todayKey: todayKey,
          ),
        ),
        const SizedBox(height: 12),
        _SpendingHeroCard(
          report: report,
          todayKey: todayKey,
          masked: masked,
          sinceLastRecord:
              report.isInProgress ? recentComparison.sinceLastRecord : null,
          onQuickAddExclusion: () => _openAddAdjustmentSheet(
            todayKey: todayKey,
            initialDateKey: report.endRefDate ?? defaultAddDate,
            initialType: AdjustmentType.salary,
          ),
        ),
        const SizedBox(height: 16),
        _CycleAdjustmentsCard(
          title: '排除记录',
          adjustments: cycleAdjustments,
          report: report,
          masked: masked,
          onAdd: () => _openAddAdjustmentSheet(
            todayKey: todayKey,
            initialDateKey: defaultAddDate,
          ),
          onDelete: _deleteAdjustment,
        ),
        const SizedBox(height: 16),
        _CycleComparisonChartCard(
          reports: recentReports,
          selectedCycleKey: report.cycleKey,
          masked: masked,
        ),
      ],
    );
  }

  static String _defaultDateForCycle(PayCycleRow cycle, String todayKey) {
    final maxAllowed =
        DateKey.isAfter(cycle.endDate, todayKey) ? todayKey : cycle.endDate;
    if (DateKey.isAfter(cycle.startDate, maxAllowed)) {
      return cycle.startDate;
    }
    return maxAllowed;
  }

  Future<void> _switchToPreviousCycle(
    String currentShownKey, {
    required PaydayConfig config,
  }) async {
    final prevKey = offsetCycleKey(currentShownKey, -1);
    final repo = ref.read(payCycleRepositoryProvider);
    final service = ref.read(paydayExpenseServiceProvider);
    try {
      await service.ensureCycleExists(
        cycleKey: prevKey,
        config: config,
        repo: repo,
      );
      if (mounted) {
        ref.read(selectedCycleKeyProvider.notifier).select(prevKey);
      }
    } on StateError catch (e) {
      _showErrorSnack(e.message);
    }
  }

  Future<void> _pickStartDateOverride(
    PayCycleRow cycle, {
    required String todayKey,
  }) async {
    final maxAllowedDate = DateKey.isAfter(cycle.endDate, todayKey)
        ? todayKey
        : cycle.endDate;
    final initial = DateKey.parse(cycle.startDate);
    final last = DateKey.parse(maxAllowedDate);
    final safeInitial = initial.isAfter(last) ? last : initial;

    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: last,
    );
    if (picked == null || !mounted) return;

    final newStartDate = DateKey.format(picked);
    try {
      await ref.read(payCycleRepositoryProvider).overrideCycleStartDate(
            cycleKey: cycle.cycleKey,
            newStartDate: newStartDate,
          );
    } on ArgumentError catch (e) {
      _showErrorSnack(e.message?.toString() ?? '起始日期无效或与上一周期冲突');
    } on StateError catch (e) {
      _showErrorSnack(e.message);
    }
  }

  Future<void> _openAddAdjustmentSheet({
    required String todayKey,
    required String initialDateKey,
    AdjustmentType initialType = AdjustmentType.otherInflow,
  }) async {
    if (_mutatingAdjustment) return;
    final masked = ref.read(amountMaskedProvider);
    final result = await _AdjustmentSheet.show(
      context,
      todayKey: todayKey,
      initialDateKey: initialDateKey,
      initialType: initialType,
      masked: masked,
    );
    if (result == null || !mounted) return;
    setState(() => _mutatingAdjustment = true);
    try {
      await ref.read(payCycleRepositoryProvider).addAdjustment(
            cycleKey: null,
            recordDate: result.recordDate,
            type: result.type,
            amountCents: result.amountCents,
            label: result.label,
            now: effectiveNowForDateKey(todayKey),
          );
    } on Object catch (error) {
      _showErrorSnack('添加记录失败：$error');
    } finally {
      if (mounted) {
        setState(() => _mutatingAdjustment = false);
      }
    }
  }

  Future<void> _deleteAdjustment(String id) async {
    if (_mutatingAdjustment) return;
    setState(() => _mutatingAdjustment = true);
    try {
      await ref.read(payCycleRepositoryProvider).deleteAdjustment(id);
    } on Object catch (error) {
      _showErrorSnack('删除记录失败：$error');
    } finally {
      if (mounted) {
        setState(() => _mutatingAdjustment = false);
      }
    }
  }

  void _showErrorSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            92 + MediaQuery.paddingOf(context).bottom,
          ),
        ),
      );
  }
}

class _PaydayOnboardingCard extends StatefulWidget {
  const _PaydayOnboardingCard({
    required this.initialConfig,
    required this.onEnable,
  });

  final PaydayConfig initialConfig;
  final Future<void> Function(PaydayConfig config) onEnable;

  @override
  State<_PaydayOnboardingCard> createState() => _PaydayOnboardingCardState();
}

class _PaydayOnboardingCardState extends State<_PaydayOnboardingCard> {
  late int _paydayDay;
  late bool _isLastDay;
  late bool _shiftWeekend;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _paydayDay = widget.initialConfig.paydayDay ?? 15;
    _isLastDay = widget.initialConfig.isLastDay;
    _shiftWeekend = widget.initialConfig.shiftWeekendToFriday;
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.onEnable(
        PaydayConfig(
          paydayEnabled: true,
          paydayDay: _isLastDay ? null : _paydayDay,
          isLastDay: _isLastDay,
          shiftWeekendToFriday: _shiftWeekend,
          defaultSalaryCents: null,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    return Material(
      key: const Key('payday_onboarding_card'),
      color: semantic.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: semantic.cardBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('设置发薪日周期', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              '按发薪日切分统计周期（如 17 日至次月 16 日）。工资、转账、退款或理财划转均按实际到账日期登记排除，绝不提前预判下期工资。',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 18),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('月末最后一天发薪'),
              subtitle: const Text('开启后自动按每月最后一天划分周期'),
              value: _isLastDay,
              onChanged: (v) => setState(() => _isLastDay = v),
            ),
            if (!_isLastDay) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                key: const Key('payday_day_dropdown'),
                initialValue: _paydayDay,
                decoration: InputDecoration(
                  labelText: '固定发薪日',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: [
                  for (var d = 1; d <= 28; d++)
                    DropdownMenuItem<int>(
                      value: d,
                      child: Text('每月 $d 日'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _paydayDay = v);
                },
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('遇周末提前至周五'),
              subtitle: const Text('发薪日逢周六/周日时自动提前至周五'),
              value: _shiftWeekend,
              onChanged: (v) => setState(() => _shiftWeekend = v),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('启用发薪周期推算'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CycleNavigator extends StatelessWidget {
  const _CycleNavigator({
    required this.cycle,
    required this.isInProgress,
    required this.remainingDays,
    required this.canGoNext,
    required this.onPrev,
    required this.onNext,
    required this.onEditStartDate,
  });

  final PayCycleRow cycle;
  final bool isInProgress;
  final int remainingDays;
  final bool canGoNext;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final VoidCallback onEditStartDate;

  static String _shortDotDate(String dateKey) =>
      dateKey.substring(5).replaceAll('-', '.');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final rangeLabel =
        '${_shortDotDate(cycle.startDate)} – ${_shortDotDate(cycle.endDate)}';
    final statusLabel =
        isInProgress ? '进行中 · 距下期还有 $remainingDays 天' : '已结束';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Row(
        children: [
          IconButton(
            key: const Key('prev_cycle_button'),
            onPressed: onPrev,
            tooltip: '上一周期',
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: InkWell(
              key: const Key('edit_cycle_start_button'),
              onTap: onEditStartDate,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            rangeLabel,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isInProgress
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            key: const Key('next_cycle_button'),
            onPressed: canGoNext ? onNext : null,
            tooltip: '下一周期',
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _SpendingHeroCard extends StatelessWidget {
  const _SpendingHeroCard({
    required this.report,
    required this.todayKey,
    required this.masked,
    required this.sinceLastRecord,
    required this.onQuickAddExclusion,
  });

  final PayCycleReport report;
  final String todayKey;
  final bool masked;
  final BalanceComparisonPeriod? sinceLastRecord;
  final VoidCallback onQuickAddExclusion;

  static String _shortMd(String dateKey) => dateKey.substring(5);

  static String _formatShortRange(String startKey, String endKey) {
    final sameYear = startKey.substring(0, 4) == endKey.substring(0, 4);
    final startLabel = sameYear ? startKey.substring(5) : startKey.substring(2);
    final endLabel = sameYear ? endKey.substring(5) : endKey.substring(2);
    return '$startLabel → $endLabel';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final headlineTitle = report.isInProgress ? '本期真实支出' : '本期推算支出';
    final showSavingsBadge =
        report.dataStatus == PayCycleDataStatus.ready &&
            report.hasConfirmedSalary &&
            report.savingsRate != null;

    return Container(
      key: const Key('payday_spending_hero_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  headlineTitle,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
              ),
              const SizedBox(width: 8),
              if (showSavingsBadge)
                Container(
                  key: const Key('savings_rate_badge'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '储蓄率 ${(report.savingsRate! * 100).toStringAsFixed(1)}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  '流动资金 − 负债',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (report.dataStatus == PayCycleDataStatus.noSnapshot) ...[
            Text(
              '--',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _InlineBanner(
              bannerKey: const Key('cycle_empty_state_banner'),
              color: theme.colorScheme.primary,
              text: '本周期尚未更新流动账户余额，更新一次余额后即可推算真实支出',
            ),
          ] else if (report.dataStatus == PayCycleDataStatus.baselineOnly) ...[
            Text(
              '--',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '初始基准 (${_shortMd(report.startRefDate!)})',
                  style: theme.textTheme.bodySmall,
                ),
                AmountText(
                  report.startLiquidNetCents,
                  masked: masked,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _InlineBanner(
              bannerKey: const Key('cycle_baseline_only_banner'),
              color: theme.colorScheme.primary,
              text: '已于 ${report.startRefDate} 建立首个余额基准，下次更新余额后即可推算真实支出',
            ),
          ] else ...[
            AmountText(
              report.estimatedSpendingCents,
              masked: masked,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('日均支出 ', style: theme.textTheme.bodySmall),
                    AmountText(
                      report.dailyAverageCents,
                      masked: masked,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Text(
                  report.isInProgress && report.endRefDate != todayKey
                      ? '${report.elapsedDays}天 · 截至 ${_shortMd(report.endRefDate!)}'
                      : '${report.elapsedDays}天',
                  style: theme.textTheme.bodySmall,
                ),
                if (report.isManualOverride)
                  Text(
                    '已校准起始日',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),
            if (report.isFirstCycleFallback) ...[
              const SizedBox(height: 12),
              _InlineBanner(
                bannerKey: const Key('first_cycle_fallback_banner'),
                color: theme.colorScheme.primary,
                text: '首期以首个记账日 ${report.startRefDate} 为期初基准',
              ),
            ],
            if (report.hasNegativeSpendingWarning) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('negative_spending_banner'),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                decoration: BoxDecoration(
                  color: semantic.negative.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: semantic.negative,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '期间流动余额净增，可能有未排除的工资、转账或赎回',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('quick_add_exclusion_button'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: onQuickAddExclusion,
                        child: const Text('去补登排除'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '期初余额 + 排除入账 − ${report.isInProgress ? '当前' : '期末'}余额 = 真实支出',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _FormulaRow(
                    label: report.isStartCarriedForward
                        ? '期初余额 · 沿用 ${_shortMd(report.carriedFromDate!)}'
                        : '期初余额 · ${_shortMd(report.startRefDate!)}',
                    cents: report.startLiquidNetCents,
                    masked: masked,
                  ),
                  const SizedBox(height: 6),
                  _FormulaRow(
                    label: '排除入账',
                    cents: report.netExcludedInflowCents,
                    masked: masked,
                    showPlusSign: true,
                  ),
                  const SizedBox(height: 6),
                  _FormulaRow(
                    label:
                        '${report.isInProgress ? '当前' : '期末'}余额 · ${_shortMd(report.endRefDate!)}',
                    cents: report.endLiquidNetCents,
                    masked: masked,
                  ),
                  Divider(height: 16, color: semantic.cardBorder),
                  _FormulaRow(
                    label: '真实支出',
                    cents: report.estimatedSpendingCents,
                    masked: masked,
                    emphasize: true,
                  ),
                ],
              ),
            ),
          ],
          if (sinceLastRecord != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, thickness: 1, color: semantic.cardBorder),
            const SizedBox(height: 12),
            _BalanceComparisonRow(
              rowKey: const Key('recent_change_since_last'),
              title: '距上次记账',
              subtitle: sinceLastRecord!.hasAdjustments
                  ? '${_formatShortRange(sinceLastRecord!.startRefDate, sinceLastRecord!.endRefDate)} · ${sinceLastRecord!.elapsedDays}天 · 已含排除项'
                  : '${_formatShortRange(sinceLastRecord!.startRefDate, sinceLastRecord!.endRefDate)} · ${sinceLastRecord!.elapsedDays}天',
              period: sinceLastRecord!,
              masked: masked,
              theme: theme,
              semantic: semantic,
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineBanner extends StatelessWidget {
  const _InlineBanner({
    required this.bannerKey,
    required this.color,
    required this.text,
  });

  final Key bannerKey;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: bannerKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormulaRow extends StatelessWidget {
  const _FormulaRow({
    required this.label,
    required this.cents,
    required this.masked,
    this.showPlusSign = false,
    this.emphasize = false,
  });

  final String label;
  final int cents;
  final bool masked;
  final bool showPlusSign;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: emphasize
                ? theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)
                : theme.textTheme.bodySmall,
          ),
        ),
        const SizedBox(width: 8),
        AmountText(
          cents,
          masked: masked,
          showPlusSign: showPlusSign,
          style: emphasize
              ? theme.textTheme.titleMedium?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                )
              : theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
        ),
      ],
    );
  }
}

class _CycleAdjustmentsCard extends StatefulWidget {
  const _CycleAdjustmentsCard({
    required this.title,
    required this.adjustments,
    required this.masked,
    required this.onAdd,
    required this.onDelete,
    this.report,
  });

  final String title;
  final List<CycleAdjustmentRow> adjustments;
  final PayCycleReport? report;
  final bool masked;
  final VoidCallback onAdd;
  final ValueChanged<String> onDelete;

  static const int _collapsedCap = 20;

  @override
  State<_CycleAdjustmentsCard> createState() => _CycleAdjustmentsCardState();
}

class _CycleAdjustmentsCardState extends State<_CycleAdjustmentsCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final adjustments = widget.adjustments;
    final hasOverflow = adjustments.length > _CycleAdjustmentsCard._collapsedCap;
    final visibleCount = (!hasOverflow || _expanded)
        ? adjustments.length
        : _CycleAdjustmentsCard._collapsedCap;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: const Key('add_adjustment_button'),
                onPressed: widget.onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('登记排除'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (adjustments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  '到账工资、朋友转账、退款或理财划转时，按实际日期登记排除',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < visibleCount; i++) ...[
                  _AdjustmentRow(
                    row: adjustments[i],
                    statusNote: _statusNoteFor(adjustments[i], widget.report),
                    masked: widget.masked,
                    onDelete: () => widget.onDelete(adjustments[i].id),
                  ),
                  if (i < visibleCount - 1)
                    Divider(height: 14, color: semantic.cardBorder),
                ],
                if (hasOverflow) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    key: const Key('toggle_all_adjustments_button'),
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded ? '收起' : '展开全部 ${adjustments.length} 条',
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  static String? _statusNoteFor(
    CycleAdjustmentRow row,
    PayCycleReport? report,
  ) {
    if (report == null) return null;
    if (report.dataStatus == PayCycleDataStatus.noSnapshot) {
      return '待更新余额生效';
    }
    if (report.dataStatus == PayCycleDataStatus.baselineOnly) {
      if (report.startRefDate != null &&
          row.recordDate.compareTo(report.startRefDate!) <= 0) {
        return '含于期初基准';
      }
      return '待更新余额生效';
    }
    if (report.endRefDate != null &&
        row.recordDate.compareTo(report.endRefDate!) > 0) {
      return '待更新余额生效';
    }
    if (report.startRefDate != null &&
        row.recordDate.compareTo(report.startRefDate!) <= 0) {
      return '含于期初基准';
    }
    return null;
  }
}

class _AdjustmentRow extends StatelessWidget {
  const _AdjustmentRow({
    required this.row,
    required this.statusNote,
    required this.masked,
    required this.onDelete,
  });

  final CycleAdjustmentRow row;
  final String? statusNote;
  final bool masked;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final type = AdjustmentType.fromStorage(row.type);
    final isOutflowToInvest = type == AdjustmentType.toInvestment;
    final badgeColor = isOutflowToInvest ? semantic.investment : semantic.liquid;
    final dateShort = row.recordDate.substring(5);
    final subtitle =
        statusNote == null ? dateShort : '$dateShort · $statusNote';

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            type.displayName,
            style: theme.textTheme.labelMedium?.copyWith(
              color: badgeColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.label?.trim().isNotEmpty == true
                    ? row.label!
                    : type.displayName,
                style: theme.textTheme.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        AmountText(
          row.amountCents,
          masked: masked,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        IconButton(
          onPressed: onDelete,
          tooltip: '删除',
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.delete_outline_rounded,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _CycleComparisonChartCard extends StatelessWidget {
  const _CycleComparisonChartCard({
    required this.reports,
    required this.selectedCycleKey,
    required this.masked,
  });

  final List<PayCycleReport> reports;
  final String selectedCycleKey;
  final bool masked;

  static String _shortDotDate(String dateKey) =>
      dateKey.substring(5).replaceAll('-', '.');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    final readyReports = reports
        .where((r) => r.dataStatus == PayCycleDataStatus.ready)
        .toList(growable: false);
    final bounds = computeSafeYBounds(
      [for (final r in readyReports) r.estimatedSpendingCents / 100.0],
      includeZero: true,
    );
    final yInterval = math.max(1.0, (bounds.maxY - bounds.minY) / 4);

    return Container(
      key: const Key('payday_cycles_chart_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('近6周期支出对比', style: theme.textTheme.titleMedium),
          const SizedBox(height: 14),
          if (readyReports.isEmpty)
            const SizedBox(
              height: 140,
              child: Center(child: Text('暂无足够周期对比数据')),
            )
          else
            SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  minY: bounds.minY,
                  maxY: bounds.maxY,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: semantic.cardBorder,
                      strokeWidth: 1,
                    ),
                  ),
                  extraLinesData: bounds.minY < 0
                      ? ExtraLinesData(
                          horizontalLines: [
                            HorizontalLine(
                              y: 0,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.45),
                              strokeWidth: 1.2,
                            ),
                          ],
                        )
                      : null,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => semantic.frostedFill,
                      tooltipBorder: BorderSide(color: semantic.frostedBorder),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final r = readyReports[groupIndex];
                        final amountStr = masked
                            ? AmountText.maskedPlaceholder
                            : MoneyParser.formatCents(r.estimatedSpendingCents);
                        final statusSuffix = r.isInProgress ? ' (进行中)' : '';
                        return BarTooltipItem(
                          '${_shortDotDate(r.startDate)}–${_shortDotDate(r.endDate)}$statusSuffix\n$amountStr',
                          theme.textTheme.bodySmall!.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontSize: 11,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 58,
                        interval: yInterval,
                        getTitlesWidget: (value, meta) {
                          if (value == meta.min || value == meta.max) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              formatCompactAxisYuan(value, masked: masked),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= readyReports.length) {
                            return const SizedBox.shrink();
                          }
                          final startLabel =
                              _shortDotDate(readyReports[idx].startDate);
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              startLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                                fontWeight: readyReports[idx].cycleKey ==
                                        selectedCycleKey
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < readyReports.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: readyReports[i].estimatedSpendingCents / 100.0,
                            width: 20,
                            borderRadius: BorderRadius.circular(6),
                            color: readyReports[i].cycleKey == selectedCycleKey
                                ? theme.colorScheme.primary
                                : theme.colorScheme.primary
                                    .withValues(alpha: 0.72),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdjustmentSheetResult {
  const _AdjustmentSheetResult({
    required this.recordDate,
    required this.type,
    required this.amountCents,
    this.label,
  });

  final String recordDate;
  final AdjustmentType type;
  final int amountCents;
  final String? label;
}

class _AdjustmentSheet extends StatefulWidget {
  const _AdjustmentSheet({
    required this.todayKey,
    required this.initialDateKey,
    required this.initialType,
    required this.masked,
  });

  final String todayKey;
  final String initialDateKey;
  final AdjustmentType initialType;
  final bool masked;

  static Future<_AdjustmentSheetResult?> show(
    BuildContext context, {
    required String todayKey,
    required String initialDateKey,
    AdjustmentType initialType = AdjustmentType.otherInflow,
    bool masked = false,
  }) {
    return showModalBottomSheet<_AdjustmentSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AdjustmentSheet(
        todayKey: todayKey,
        initialDateKey: initialDateKey,
        initialType: initialType,
        masked: masked,
      ),
    );
  }

  @override
  State<_AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends State<_AdjustmentSheet> {
  late String _recordDate;
  late AdjustmentType _type;
  final _amountController = TextEditingController();
  final _labelController = TextEditingController();
  String? _error;

  static String _helperTextFor(AdjustmentType type) {
    return switch (type) {
      AdjustmentType.salary => '实际到账工资，按到账日期排除并自动计算储蓄率',
      AdjustmentType.otherInflow => '朋友转账、退款、报销、奖金等，会从余额增长中排除',
      AdjustmentType.toInvestment => '流动资金转去买基金/股票等，避免被误算成消费',
      AdjustmentType.fromInvestment => '卖出基金/股票回流流动资金，避免冲减真实消费',
    };
  }

  @override
  void initState() {
    super.initState();
    _recordDate = DateKey.isAfter(widget.initialDateKey, widget.todayKey)
        ? widget.todayKey
        : widget.initialDateKey;
    _type = widget.initialType;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final last = DateKey.parse(widget.todayKey);
    final initial = DateKey.parse(_recordDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(last) ? last : initial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: last,
    );
    if (picked != null && mounted) {
      setState(() => _recordDate = DateKey.format(picked));
    }
  }

  void _save() {
    final cents = MoneyParser.tryParseToCents(_amountController.text);
    if (cents == null || cents <= 0) {
      setState(() => _error = '请输入大于 0 的有效金额');
      return;
    }
    final label = _labelController.text.trim();
    Navigator.of(context).pop(
      _AdjustmentSheetResult(
        recordDate: _recordDate,
        type: _type,
        amountCents: cents,
        label: label.isEmpty ? null : label,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final dateLabel = _recordDate == widget.todayKey ? '今天' : _recordDate;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: FrostedContainer(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('登记非消费排除', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in AdjustmentType.values)
                    ChoiceChip(
                      label: Text(item.displayName),
                      selected: item == _type,
                      onSelected: (_) => setState(() => _type = item),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _helperTextFor(_type),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  key: const Key('adjustment_date_chip'),
                  avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text('发生日期：$dateLabel'),
                  onPressed: _pickDate,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('adjustment_amount_field'),
                controller: _amountController,
                obscureText: widget.masked,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '金额',
                  prefixText: '¥ ',
                  errorText: _error,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('adjustment_label_field'),
                controller: _labelController,
                decoration: InputDecoration(
                  labelText: '备注（选填）',
                  hintText: '例如：实发工资 / 朋友转账 / 定投转入',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('保存记录'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CycleSyncErrorCard extends StatelessWidget {
  const _CycleSyncErrorCard({
    required this.error,
    required this.onRetry,
    this.compact = false,
  });

  final Object? error;
  final VoidCallback onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final detail = error == null
        ? '周期日期可能存在冲突，请点击重试或检查历史周期设置。'
        : '周期同步异常：$error';

    return Container(
      key: const Key('payday_cycle_error_card'),
      padding: EdgeInsets.all(compact ? 14 : 20),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: semantic.negative.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 20,
                color: semantic.negative,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '发薪周期同步失败',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: semantic.negative,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const Key('retry_cycle_sync_button'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('重试同步'),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSpendingOverviewCard extends StatelessWidget {
  const _QuickSpendingOverviewCard({
    required this.comparison,
    required this.masked,
    required this.onAddExclusion,
  });

  final RecentBalanceComparison comparison;
  final bool masked;
  final VoidCallback onAddExclusion;

  static String _formatShortRange(String startKey, String endKey) {
    final sameYear = startKey.substring(0, 4) == endKey.substring(0, 4);
    final startLabel = sameYear ? startKey.substring(5) : startKey.substring(2);
    final endLabel = sameYear ? endKey.substring(5) : endKey.substring(2);
    return '$startLabel → $endLabel';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final sinceLast = comparison.sinceLastRecord;
    final sinceMonth = comparison.sinceMonthStart;

    return Container(
      key: const Key('recent_balance_changes_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '账面变化',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (comparison.isLiquidOnly)
                Text(
                  '流动资金 − 负债',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 4),
              TextButton(
                key: const Key('quick_overview_add_exclusion_button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onAddExclusion,
                child: const Text('+ 排除'),
              ),
            ],
          ),
          if (sinceLast != null) ...[
            const SizedBox(height: 12),
            _BalanceComparisonRow(
              rowKey: const Key('recent_change_since_last'),
              title: '距上次记账',
              subtitle: sinceLast.hasAdjustments
                  ? '${_formatShortRange(sinceLast.startRefDate, sinceLast.endRefDate)} · ${sinceLast.elapsedDays}天 · 已含排除项'
                  : '${_formatShortRange(sinceLast.startRefDate, sinceLast.endRefDate)} · ${sinceLast.elapsedDays}天',
              period: sinceLast,
              masked: masked,
              theme: theme,
              semantic: semantic,
            ),
          ],
          if (sinceLast != null && sinceMonth != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(
                height: 1,
                thickness: 1,
                color: semantic.cardBorder,
              ),
            ),
          ] else if (sinceLast == null && sinceMonth != null) ...[
            const SizedBox(height: 12),
          ],
          if (sinceMonth != null)
            _BalanceComparisonRow(
              rowKey: const Key('recent_change_since_period_start'),
              title: comparison.isCycleScoped ? '本周期至今' : '本月至今',
              subtitle: sinceMonth.hasAdjustments
                  ? '${_formatShortRange(sinceMonth.startRefDate, sinceMonth.endRefDate)} · ${sinceMonth.elapsedDays}天 · 已含排除项'
                  : '${_formatShortRange(sinceMonth.startRefDate, sinceMonth.endRefDate)} · ${sinceMonth.elapsedDays}天',
              period: sinceMonth,
              masked: masked,
              theme: theme,
              semantic: semantic,
            ),
        ],
      ),
    );
  }
}

class _BalanceComparisonRow extends StatelessWidget {
  const _BalanceComparisonRow({
    required this.rowKey,
    required this.title,
    required this.subtitle,
    required this.period,
    required this.masked,
    required this.theme,
    required this.semantic,
  });

  final Key rowKey;
  final String title;
  final String subtitle;
  final BalanceComparisonPeriod period;
  final bool masked;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final deltaColor = period.deltaCents > 0
        ? semantic.positive
        : period.deltaCents < 0
            ? semantic.negative
            : theme.colorScheme.onSurfaceVariant;
    final dailyColor = period.dailyAverageDeltaCents > 0
        ? semantic.positive
        : period.dailyAverageDeltaCents < 0
            ? semantic.negative
            : theme.colorScheme.onSurfaceVariant;

    return Row(
      key: rowKey,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AmountText(
              period.deltaCents,
              masked: masked,
              showPlusSign: true,
              style: theme.textTheme.titleMedium?.copyWith(
                color: deltaColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '日均 ',
                  style: theme.textTheme.bodySmall,
                ),
                AmountText(
                  period.dailyAverageDeltaCents,
                  masked: masked,
                  showPlusSign: true,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: dailyColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
