import 'dart:math' as math;

import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tab 3 of Analytics Center: Payday-cycle real expense estimator.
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
    final recentComparison =
        ref.read(valuationEngineProvider).computeRecentComparison(
              accounts: accounts,
              snapshots: snapshots,
              todayKey: todayKey,
            );

    if (!config.paydayEnabled) {
      return ListView(
        key: const Key('payday_expense_list'),
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
        children: [
          if (!recentComparison.isEmpty) ...[
            _RecentBalanceChangesCard(
              comparison: recentComparison,
              masked: masked,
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
            _RecentBalanceChangesCard(
              comparison: recentComparison,
              masked: masked,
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
    final cycleAdjustments = adjustments
        .where((a) => a.cycleKey == activeCycle.cycleKey)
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

    return ListView(
      key: const Key('payday_expense_list'),
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
      children: [
        if (!recentComparison.isEmpty) ...[
          _RecentBalanceChangesCard(
            comparison: recentComparison,
            masked: masked,
          ),
          const SizedBox(height: 16),
        ],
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
          masked: masked,
        ),
        if (config.defaultSalaryCents != null &&
            config.defaultSalaryCents! > 0 &&
            !report.hasConfirmedSalary) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('confirm_salary_button'),
            onPressed: _mutatingAdjustment
                ? null
                : () => _confirmDefaultSalary(
                      cycleKey: report.cycleKey,
                      salaryCents: config.defaultSalaryCents!,
                    ),
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: Text(
              '一键确认本月工资 '
              '${masked ? AmountText.maskedPlaceholder : MoneyParser.formatCents(config.defaultSalaryCents!)}',
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _CycleAdjustmentsCard(
          adjustments: cycleAdjustments,
          masked: masked,
          onAdd: () => _openAddAdjustmentSheet(report.cycleKey),
          onDelete: (id) async {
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
          },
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

  Future<void> _confirmDefaultSalary({
    required String cycleKey,
    required int salaryCents,
  }) async {
    if (_mutatingAdjustment) return;
    setState(() => _mutatingAdjustment = true);
    try {
      await ref.read(payCycleRepositoryProvider).addAdjustment(
            cycleKey: cycleKey,
            type: AdjustmentType.salary,
            amountCents: salaryCents,
            label: '本月工资',
          );
    } on Object catch (error) {
      _showErrorSnack('确认工资失败：$error');
    } finally {
      if (mounted) {
        setState(() => _mutatingAdjustment = false);
      }
    }
  }

  Future<void> _openAddAdjustmentSheet(String cycleKey) async {
    if (_mutatingAdjustment) return;
    final result = await _AdjustmentSheet.show(context);
    if (result == null || !mounted) return;
    setState(() => _mutatingAdjustment = true);
    try {
      await ref.read(payCycleRepositoryProvider).addAdjustment(
            cycleKey: cycleKey,
            type: result.type,
            amountCents: result.amountCents,
            label: result.label,
          );
    } on Object catch (error) {
      _showErrorSnack('添加记录失败：$error');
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
  late final TextEditingController _salaryController;
  String? _salaryError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _paydayDay = widget.initialConfig.paydayDay ?? 15;
    _isLastDay = widget.initialConfig.isLastDay;
    _shiftWeekend = widget.initialConfig.shiftWeekendToFriday;
    final salary = widget.initialConfig.defaultSalaryCents;
    _salaryController = TextEditingController(
      text: salary != null && salary > 0 ? _formatEditableSalary(salary) : '',
    );
  }

  static String _formatEditableSalary(int cents) {
    final yuan = cents ~/ 100;
    final fen = cents.remainder(100).abs().toString().padLeft(2, '0');
    return '$yuan.$fen';
  }

  @override
  void dispose() {
    _salaryController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final rawSalary = _salaryController.text.trim();
    int? salaryCents;
    if (rawSalary.isNotEmpty) {
      salaryCents = MoneyParser.tryParseToCents(rawSalary);
      if (salaryCents == null || salaryCents <= 0) {
        setState(() => _salaryError = '请输入有效的正数金额，或留空');
        return;
      }
    }

    setState(() {
      _salaryError = null;
      _saving = true;
    });
    try {
      await widget.onEnable(
        PaydayConfig(
          paydayEnabled: true,
          paydayDay: _isLastDay ? null : _paydayDay,
          isLastDay: _isLastDay,
          shiftWeekendToFriday: _shiftWeekend,
          defaultSalaryCents: salaryCents,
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
            '无需逐笔记账，根据「已确认收入 - 流动净资产净增 = 推算支出」自动估算每个发薪周期的真实消费。',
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
          const SizedBox(height: 12),
          TextField(
            key: const Key('default_salary_field'),
            controller: _salaryController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: '默认月薪（选填）',
              hintText: '例如 15000，开启后可一键确认本月工资',
              prefixText: '¥ ',
              errorText: _salaryError,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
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
    required this.canGoNext,
    required this.onPrev,
    required this.onNext,
    required this.onEditStartDate,
  });

  final PayCycleRow cycle;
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      rangeLabel,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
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
    required this.masked,
  });

  final PayCycleReport report;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final savingsText = report.savingsRate == null
        ? '储蓄率 --'
        : '储蓄率 ${(report.savingsRate! * 100).toStringAsFixed(1)}%';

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
              Text('本期推算支出', style: theme.textTheme.labelMedium),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  savingsText,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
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
          Row(
            children: [
              Text('日均支出 ', style: theme.textTheme.bodySmall),
              AmountText(
                report.dailyAverageCents,
                masked: masked,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (report.isManualOverride) ...[
                const SizedBox(width: 10),
                Text(
                  '已校准起始日',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
          if (report.isFirstCycleFallback) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('first_cycle_fallback_banner'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '首期以首个快照日 ${report.startRefDate} 为基准',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (report.hasNegativeSpendingWarning) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('negative_spending_banner'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: semantic.negative.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: semantic.negative,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '本期推算支出为负值，可能尚有工资、其他收入或赎回未确认',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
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
                  '已确认收入 - 流动净资产净增 = 推算支出',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                _FormulaRow(
                  label: '已确认收入',
                  cents: report.netExternalInflowCents,
                  masked: masked,
                ),
                const SizedBox(height: 6),
                _FormulaRow(
                  label: '流动净资产净增',
                  cents: report.liquidNetDeltaCents,
                  masked: masked,
                  showPlusSign: true,
                ),
                Divider(height: 16, color: semantic.cardBorder),
                _FormulaRow(
                  label: '推算支出',
                  cents: report.estimatedSpendingCents,
                  masked: masked,
                  emphasize: true,
                ),
              ],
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
        Text(
          label,
          style: emphasize
              ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
              : theme.textTheme.bodySmall,
        ),
        const Spacer(),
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

class _CycleAdjustmentsCard extends StatelessWidget {
  const _CycleAdjustmentsCard({
    required this.adjustments,
    required this.masked,
    required this.onAdd,
    required this.onDelete,
  });

  final List<CycleAdjustmentRow> adjustments;
  final bool masked;
  final VoidCallback onAdd;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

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
                  '收支与投资划转记录',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: const Key('add_adjustment_button'),
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('补充记录'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (adjustments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  '暂无记录，可点击右上角补充工资、奖金或理财划转',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < adjustments.length; i++) ...[
                  _AdjustmentRow(
                    row: adjustments[i],
                    masked: masked,
                    onDelete: () => onDelete(adjustments[i].id),
                  ),
                  if (i < adjustments.length - 1)
                    Divider(height: 14, color: semantic.cardBorder),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _AdjustmentRow extends StatelessWidget {
  const _AdjustmentRow({
    required this.row,
    required this.masked,
    required this.onDelete,
  });

  final CycleAdjustmentRow row;
  final bool masked;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final type = AdjustmentType.fromStorage(row.type);
    final isOutflowToInvest = type == AdjustmentType.toInvestment;
    final badgeColor = isOutflowToInvest ? semantic.investment : semantic.liquid;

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
          child: Text(
            row.label?.trim().isNotEmpty == true ? row.label! : type.displayName,
            style: theme.textTheme.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    final bounds = computeSafeYBounds(
      [for (final r in reports) r.estimatedSpendingCents / 100.0],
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
          if (reports.isEmpty)
            const SizedBox(
              height: 140,
              child: Center(child: Text('暂无周期对比数据')),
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
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => semantic.frostedFill,
                      tooltipBorder: BorderSide(color: semantic.frostedBorder),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final r = reports[groupIndex];
                        final amountStr = masked
                            ? AmountText.maskedPlaceholder
                            : MoneyParser.formatCents(r.estimatedSpendingCents);
                        return BarTooltipItem(
                          '${r.cycleKey}\n$amountStr',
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
                          if (idx < 0 || idx >= reports.length) {
                            return const SizedBox.shrink();
                          }
                          final monthLabel =
                              '${reports[idx].cycleKey.substring(5)}月';
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              monthLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                                fontWeight: reports[idx].cycleKey ==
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
                    for (var i = 0; i < reports.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: reports[i].estimatedSpendingCents / 100.0,
                            width: 20,
                            borderRadius: BorderRadius.circular(6),
                            color: reports[i].cycleKey == selectedCycleKey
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
    required this.type,
    required this.amountCents,
    this.label,
  });

  final AdjustmentType type;
  final int amountCents;
  final String? label;
}

class _AdjustmentSheet extends StatefulWidget {
  const _AdjustmentSheet();

  static Future<_AdjustmentSheetResult?> show(BuildContext context) {
    return showModalBottomSheet<_AdjustmentSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AdjustmentSheet(),
    );
  }

  @override
  State<_AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends State<_AdjustmentSheet> {
  AdjustmentType _type = AdjustmentType.otherInflow;
  final _amountController = TextEditingController();
  final _labelController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    _labelController.dispose();
    super.dispose();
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
              Text('补充周期记录', style: theme.textTheme.titleLarge),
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
              const SizedBox(height: 14),
              TextField(
                controller: _amountController,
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
                controller: _labelController,
                decoration: InputDecoration(
                  labelText: '备注（选填）',
                  hintText: '例如：年终奖 / 定投转入',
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
    final detail = switch (error) {
      StateError(:final message) => message,
      ArgumentError(:final message) when message != null => message.toString(),
      Object e => e.toString(),
      null => '当前周期暂不可用，请重试或在「我的 → 发薪日设置」中调整发薪日规则。',
    };

    return Container(
      key: const Key('payday_cycle_error_card'),
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: semantic.negative.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 20,
                color: semantic.negative,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '无法生成当前发薪周期',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 6),
          Text(
            '请前往「我的 → 发薪日设置」检查发薪日规则，或点击重试。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              key: const Key('retry_cycle_sync_button'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('重试'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentBalanceChangesCard extends StatelessWidget {
  const _RecentBalanceChangesCard({
    required this.comparison,
    required this.masked,
  });

  final RecentBalanceComparison comparison;
  final bool masked;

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
          Text(
            '账面变化',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (sinceLast != null) ...[
            const SizedBox(height: 12),
            _BalanceComparisonRow(
              rowKey: const Key('recent_change_since_last'),
              title: '距上次记账',
              subtitle:
                  '${_formatShortRange(sinceLast.startRefDate, sinceLast.endRefDate)} · ${sinceLast.elapsedDays}天',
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
              rowKey: const Key('recent_change_since_month_start'),
              title: '月初至今',
              subtitle: sinceMonth.isFirstMonthFallback
                  ? '首月起 · ${sinceMonth.elapsedDays}天'
                  : '${sinceMonth.elapsedDays}天',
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
                maxLines: 1,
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
