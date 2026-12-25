import 'dart:math' as math;

import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/excluded_badge.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tab 2 of Analytics Center: Monthly / Yearly asset summary, period picker,
/// monthly net-worth breakdown (yearly mode), and per-account delta ranking.
class MonthlySummaryTab extends ConsumerWidget {
  const MonthlySummaryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayKey = ref.watch(todayKeyProvider);
    final todayDt = DateKey.parse(todayKey);
    final mode = ref.watch(summaryPeriodModeProvider);
    final masked = ref.watch(amountMaskedProvider);
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    final selectedMonth = ref.watch(selectedMonthProvider);
    final selectedYear = ref.watch(selectedYearProvider);

    final isYearly = mode == SummaryPeriodMode.yearly;
    final canGoNext = isYearly
        ? selectedYear < todayDt.year
        : (selectedMonth.year < todayDt.year ||
            (selectedMonth.year == todayDt.year &&
                selectedMonth.month < todayDt.month));

    final periodLabel = isYearly
        ? '$selectedYear年'
        : '${selectedMonth.year}年${selectedMonth.month.toString().padLeft(2, '0')}月';

    if (isYearly) {
      final yearlyAsync = ref.watch(yearlySummaryProvider);
      if (yearlyAsync.hasError) {
        return Center(child: Text('加载失败: ${yearlyAsync.error}'));
      }
      final summary = yearlyAsync.value;
      if (summary == null) {
        return const Center(child: CircularProgressIndicator());
      }

      return ListView(
        key: const Key('monthly_summary_list'),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          112 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _SummaryControlHeader(
            mode: mode,
            periodLabel: periodLabel,
            canGoNext: canGoNext,
            onSelectMode: (m) =>
                ref.read(summaryPeriodModeProvider.notifier).select(m),
            onPrev: () =>
                ref.read(selectedYearProvider.notifier).goPrevious(),
            onNext: canGoNext
                ? () =>
                    ref.read(selectedYearProvider.notifier).goNext(todayKey)
                : null,
            onTapPicker: () => _openPeriodPicker(
              context: context,
              ref: ref,
              isYearly: true,
              todayDt: todayDt,
              initialYear: selectedYear,
              initialMonth: selectedMonth.month,
            ),
            theme: theme,
            semantic: semantic,
          ),
          const SizedBox(height: 12),
          _SummaryHeroCard(
            cardKey: const Key('yearly_summary_hero_card'),
            endTitle: '年末净资产',
            changeTitle: '本年净变化 ',
            peakTitle: '年内峰值',
            troughTitle: '年内谷值',
            debtRatioTitle: '年末负债率',
            fallbackBannerText:
                summary.isFirstYearFallback ? '首年以首个快照日 ${summary.startRefDate} 为基准' : null,
            startRefDate: summary.startRefDate,
            endRefDate: summary.endRefDate,
            endNetWorthCents: summary.endNetWorthCents,
            netChangeCents: summary.netChangeCents,
            netChangeRatio: summary.netChangeRatio,
            peakNetWorthCents: summary.peakNetWorthCents,
            peakDateKey: summary.peakDateKey,
            troughNetWorthCents: summary.troughNetWorthCents,
            troughDateKey: summary.troughDateKey,
            endDebtRatio: summary.endDebtRatio,
            debtRatioDelta: summary.debtRatioDelta,
            masked: masked,
            theme: theme,
            semantic: semantic,
          ),
          const SizedBox(height: 16),
          _YearlyMonthlyBarCard(
            points: summary.monthlyPoints,
            masked: masked,
            theme: theme,
            semantic: semantic,
          ),
          const SizedBox(height: 16),
          _AccountDeltaCard(
            title: '本年账户变动排行',
            emptyText: '本年各账户余额暂无变动',
            deltas: summary.accountDeltas,
            masked: masked,
            theme: theme,
            semantic: semantic,
          ),
        ],
      );
    }

    final summaryAsync = ref.watch(monthlySummaryProvider);
    if (summaryAsync.hasError) {
      return Center(child: Text('加载失败: ${summaryAsync.error}'));
    }
    final summary = summaryAsync.value;
    if (summary == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      key: const Key('monthly_summary_list'),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        112 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _SummaryControlHeader(
          mode: mode,
          periodLabel: periodLabel,
          canGoNext: canGoNext,
          onSelectMode: (m) =>
              ref.read(summaryPeriodModeProvider.notifier).select(m),
          onPrev: () => ref.read(selectedMonthProvider.notifier).goPrevious(),
          onNext: canGoNext
              ? () => ref.read(selectedMonthProvider.notifier).goNext(todayKey)
              : null,
          onTapPicker: () => _openPeriodPicker(
            context: context,
            ref: ref,
            isYearly: false,
            todayDt: todayDt,
            initialYear: selectedMonth.year,
            initialMonth: selectedMonth.month,
          ),
          theme: theme,
          semantic: semantic,
        ),
        const SizedBox(height: 12),
        _SummaryHeroCard(
          cardKey: const Key('monthly_summary_hero_card'),
          endTitle: '月末净资产',
          changeTitle: '本月净变化 ',
          peakTitle: '月内峰值',
          troughTitle: '月内谷值',
          debtRatioTitle: '月末负债率',
          fallbackBannerText:
              summary.isFirstMonthFallback ? '首月以首个快照日 ${summary.startRefDate} 为基准' : null,
          startRefDate: summary.startRefDate,
          endRefDate: summary.endRefDate,
          endNetWorthCents: summary.endNetWorthCents,
          netChangeCents: summary.netChangeCents,
          netChangeRatio: summary.netChangeRatio,
          peakNetWorthCents: summary.peakNetWorthCents,
          peakDateKey: summary.peakDateKey,
          troughNetWorthCents: summary.troughNetWorthCents,
          troughDateKey: summary.troughDateKey,
          endDebtRatio: summary.endDebtRatio,
          debtRatioDelta: summary.debtRatioDelta,
          masked: masked,
          theme: theme,
          semantic: semantic,
        ),
        const SizedBox(height: 16),
        _AccountDeltaCard(
          title: '账户变动排行',
          emptyText: '本月各账户余额暂无变动',
          deltas: summary.accountDeltas,
          masked: masked,
          theme: theme,
          semantic: semantic,
        ),
      ],
    );
  }

  Future<void> _openPeriodPicker({
    required BuildContext context,
    required WidgetRef ref,
    required bool isYearly,
    required DateTime todayDt,
    required int initialYear,
    required int initialMonth,
  }) async {
    final snapshots = ref.read(allSnapshotsProvider).value ?? const [];
    final earliestYear = snapshots.isEmpty
        ? todayDt.year - 2
        : math.min(
            todayDt.year - 2,
            snapshots
                .map((s) => int.tryParse(s.recordDate.substring(0, 4)) ?? todayDt.year)
                .reduce(math.min),
          );

    final picked = await showModalBottomSheet<({int year, int month})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _YearMonthPickerSheet(
        isYearly: isYearly,
        minYear: earliestYear,
        maxDate: todayDt,
        initialYear: initialYear,
        initialMonth: initialMonth,
      ),
    );
    if (picked == null || !context.mounted) return;
    if (isYearly) {
      ref.read(selectedYearProvider.notifier).select(picked.year);
    } else {
      ref
          .read(selectedMonthProvider.notifier)
          .select(picked.year, picked.month);
    }
  }
}

class _SummaryControlHeader extends StatelessWidget {
  const _SummaryControlHeader({
    required this.mode,
    required this.periodLabel,
    required this.canGoNext,
    required this.onSelectMode,
    required this.onPrev,
    required this.onNext,
    required this.onTapPicker,
    required this.theme,
    required this.semantic,
  });

  final SummaryPeriodMode mode;
  final String periodLabel;
  final bool canGoNext;
  final ValueChanged<SummaryPeriodMode> onSelectMode;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final VoidCallback onTapPicker;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          key: const Key('summary_period_mode_toggle'),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: semantic.cardBorder,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in SummaryPeriodMode.values)
                InkWell(
                  key: Key('summary_mode_${item.name}'),
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onSelectMode(item),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: item == mode
                          ? semantic.cardBackground
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      item.displayName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: item == mode
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight:
                            item == mode ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Material(
            color: semantic.cardBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: semantic.cardBorder, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                IconButton(
                  key: const Key('prev_month_button'),
                  onPressed: onPrev,
                  visualDensity: VisualDensity.compact,
                  tooltip: mode == SummaryPeriodMode.yearly ? '上一年' : '上个月',
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: InkWell(
                    key: const Key('summary_period_picker_trigger'),
                    onTap: onTapPicker,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              periodLabel,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.arrow_drop_down_rounded,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('next_month_button'),
                  onPressed: canGoNext ? onNext : null,
                  visualDensity: VisualDensity.compact,
                  tooltip: mode == SummaryPeriodMode.yearly ? '下一年' : '下个月',
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _YearMonthPickerSheet extends StatefulWidget {
  const _YearMonthPickerSheet({
    required this.isYearly,
    required this.minYear,
    required this.maxDate,
    required this.initialYear,
    required this.initialMonth,
  });

  final bool isYearly;
  final int minYear;
  final DateTime maxDate;
  final int initialYear;
  final int initialMonth;

  @override
  State<_YearMonthPickerSheet> createState() => _YearMonthPickerSheetState();
}

class _YearMonthPickerSheetState extends State<_YearMonthPickerSheet> {
  late int _year;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear.clamp(widget.minYear, widget.maxDate.year);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final years = [
      for (var y = widget.maxDate.year; y >= widget.minYear; y--) y,
    ];

    return Material(
      color: semantic.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            20 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.isYearly ? '选择年份' : '选择年月',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final y in years)
                    ChoiceChip(
                      key: Key('picker_year_$y'),
                      label: Text('$y年'),
                      selected: y == _year,
                      onSelected: (_) {
                        if (widget.isYearly) {
                          Navigator.of(context).pop((year: y, month: 1));
                        } else {
                          setState(() => _year = y);
                        }
                      },
                    ),
                ],
              ),
              if (!widget.isYearly) ...[
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 12,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 48,
                  ),
                  itemBuilder: (context, index) {
                    final m = index + 1;
                    final disabled = _year > widget.maxDate.year ||
                        (_year == widget.maxDate.year &&
                            m > widget.maxDate.month);
                    final selected =
                        _year == widget.initialYear && m == widget.initialMonth;
                    return OutlinedButton(
                      key: Key('picker_month_$m'),
                      onPressed: disabled
                          ? null
                          : () => Navigator.of(context)
                              .pop((year: _year, month: m)),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: selected
                            ? theme.colorScheme.primary.withValues(alpha: 0.12)
                            : null,
                        side: BorderSide(
                          color: selected
                              ? theme.colorScheme.primary
                              : semantic.cardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text('$m月'),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryHeroCard extends StatelessWidget {
  const _SummaryHeroCard({
    required this.cardKey,
    required this.endTitle,
    required this.changeTitle,
    required this.peakTitle,
    required this.troughTitle,
    required this.debtRatioTitle,
    required this.fallbackBannerText,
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
    required this.masked,
    required this.theme,
    required this.semantic,
  });

  final Key cardKey;
  final String endTitle;
  final String changeTitle;
  final String peakTitle;
  final String troughTitle;
  final String debtRatioTitle;
  final String? fallbackBannerText;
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
  final bool masked;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final netChangeColor = netChangeCents > 0
        ? semantic.positive
        : (netChangeCents < 0
            ? semantic.negative
            : theme.colorScheme.onSurfaceVariant);

    final netRatioText = netChangeRatio == null
        ? '--'
        : '${netChangeRatio! >= 0 ? '+' : ''}${(netChangeRatio! * 100).toStringAsFixed(2)}%';

    final debtRatioText = endDebtRatio == null
        ? '>100%'
        : '${(endDebtRatio! * 100).toStringAsFixed(1)}%';

    final debtDelta = debtRatioDelta;
    final debtDeltaText = debtDelta == null
        ? '--'
        : '${debtDelta >= 0 ? '+' : ''}${(debtDelta * 100).toStringAsFixed(1)}%';
    final debtDeltaColor = debtDelta == null || debtDelta == 0
        ? theme.colorScheme.onSurfaceVariant
        : (debtDelta < 0 ? semantic.positive : semantic.negative);

    return Container(
      key: cardKey,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(endTitle, style: theme.textTheme.labelMedium),
              Text(
                '基期 $startRefDate → $endRefDate',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AmountText(
            endNetWorthCents,
            masked: masked,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(changeTitle, style: theme.textTheme.bodySmall),
              AmountText(
                netChangeCents,
                masked: masked,
                showPlusSign: true,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: netChangeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: netChangeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  netRatioText,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: netChangeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (fallbackBannerText != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                fallbackBannerText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        title: peakTitle,
                        valueWidget: AmountText(
                          peakNetWorthCents,
                          masked: masked,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: peakDateKey,
                        theme: theme,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricTile(
                        title: troughTitle,
                        valueWidget: AmountText(
                          troughNetWorthCents,
                          masked: masked,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: troughDateKey,
                        theme: theme,
                      ),
                    ),
                  ],
                ),
                Divider(height: 20, color: semantic.cardBorder),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        title: debtRatioTitle,
                        valueWidget: Text(
                          debtRatioText,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: '负债 / 总资产',
                        theme: theme,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricTile(
                        title: '负债率变化',
                        valueWidget: Text(
                          debtDeltaText,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: debtDeltaColor,
                          ),
                        ),
                        subtitle: '较基期变动',
                        theme: theme,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _YearlyMonthlyBarCard extends StatelessWidget {
  const _YearlyMonthlyBarCard({
    required this.points,
    required this.masked,
    required this.theme,
    required this.semantic,
  });

  final List<YearlyMonthlyPoint> points;
  final bool masked;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final values = [for (final p in points) p.netWorthCents / 100.0];
    final bounds = computeSafeYBounds(values, includeZero: true);
    final yInterval = math.max(1.0, (bounds.maxY - bounds.minY) / 4);

    return Container(
      key: const Key('yearly_monthly_bar_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('各月净资产对比', style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          if (points.isEmpty)
            const SizedBox(
              height: 140,
              child: Center(child: Text('本年暂无月度数据')),
            )
          else
            SizedBox(
              height: 185,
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
                        final p = points[groupIndex];
                        final nw = masked
                            ? AmountText.maskedPlaceholder
                            : MoneyParser.formatCents(p.netWorthCents);
                        final delta = masked
                            ? AmountText.maskedPlaceholder
                            : MoneyParser.formatCents(
                                p.netChangeCents,
                                showPlusSign: true,
                              );
                        return BarTooltipItem(
                          '${p.month}月\n净资产: $nw\n月变动: $delta',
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
                        reservedSize: 22,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          if (points.length > 6 &&
                              idx.isOdd &&
                              idx != points.length - 1) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              '${points[idx].month}月',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < points.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: points[i].netWorthCents / 100.0,
                            width: points.length <= 6 ? 18 : 12,
                            color: points[i].netChangeCents >= 0
                                ? theme.colorScheme.primary
                                : semantic.negative,
                            borderRadius: points[i].netWorthCents >= 0
                                ? const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  )
                                : const BorderRadius.vertical(
                                    bottom: Radius.circular(6),
                                  ),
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

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.title,
    required this.valueWidget,
    required this.subtitle,
    required this.theme,
  });

  final String title;
  final Widget valueWidget;
  final String subtitle;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        valueWidget,
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

class _AccountDeltaCard extends StatelessWidget {
  const _AccountDeltaCard({
    required this.title,
    required this.emptyText,
    required this.deltas,
    required this.masked,
    required this.theme,
    required this.semantic,
  });

  final String title;
  final String emptyText;
  final List<AccountDeltaItem> deltas;
  final bool masked;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('monthly_account_delta_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          if (deltas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  emptyText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < deltas.length; i++) ...[
                  _AccountDeltaRow(
                    item: deltas[i],
                    masked: masked,
                    theme: theme,
                    semantic: semantic,
                  ),
                  if (i < deltas.length - 1)
                    Divider(height: 18, color: semantic.cardBorder),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _AccountDeltaRow extends StatelessWidget {
  const _AccountDeltaRow({
    required this.item,
    required this.masked,
    required this.theme,
    required this.semantic,
  });

  final AccountDeltaItem item;
  final bool masked;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final isLiability = item.category == AssetCategory.liability;
    final isPositiveImpact =
        isLiability ? item.deltaCents < 0 : item.deltaCents > 0;
    final deltaColor =
        isPositiveImpact ? semantic.positive : semantic.negative;

    final startStr = masked
        ? AmountText.maskedPlaceholder
        : MoneyParser.formatCents(item.startCents);
    final endStr = masked
        ? AmountText.maskedPlaceholder
        : MoneyParser.formatCents(item.endCents);

    return Row(
      children: [
        AccountIcon(
          iconKey: item.iconKey,
          fallbackName: item.accountName,
          accentColor: item.accentColor,
          size: 34,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      item.accountName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!item.includeInTotal) ...[
                    const SizedBox(width: 6),
                    const ExcludedBadge(),
                  ],
                ],
              ),
              Text(
                '$startStr → $endStr',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        AmountText(
          item.deltaCents,
          masked: masked,
          showPlusSign: true,
          style: theme.textTheme.titleMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: deltaColor,
          ),
        ),
      ],
    );
  }
}
