import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tab 2 of Analytics Center: Monthly net-worth summary and per-account delta
/// breakdown.
class MonthlySummaryTab extends ConsumerWidget {
  const MonthlySummaryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayKey = ref.watch(todayKeyProvider);
    final todayDt = DateKey.parse(todayKey);
    final selected = ref.watch(selectedMonthProvider);
    final isAtCurrentMonth = selected.year > todayDt.year ||
        (selected.year == todayDt.year && selected.month >= todayDt.month);
    final summaryAsync = ref.watch(monthlySummaryProvider);
    final masked = ref.watch(amountMaskedProvider);
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    if (summaryAsync.hasError) {
      return Center(child: Text('加载失败: ${summaryAsync.error}'));
    }

    final summary = summaryAsync.value;
    if (summary == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final monthLabel =
        '${selected.year}年${selected.month.toString().padLeft(2, '0')}月';

    return ListView(
      key: const Key('monthly_summary_list'),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        112 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _MonthNavigator(
          label: monthLabel,
          canGoNext: !isAtCurrentMonth,
          onPrev: () => ref.read(selectedMonthProvider.notifier).goPrevious(),
          onNext: isAtCurrentMonth
              ? null
              : () => ref.read(selectedMonthProvider.notifier).goNext(todayKey),
          theme: theme,
          semantic: semantic,
        ),
        const SizedBox(height: 12),
        _MonthlyHeroCard(
          summary: summary,
          masked: masked,
          theme: theme,
          semantic: semantic,
        ),
        const SizedBox(height: 16),
        _AccountDeltaCard(
          deltas: summary.accountDeltas,
          masked: masked,
          theme: theme,
          semantic: semantic,
        ),
      ],
    );
  }
}

class _MonthNavigator extends StatelessWidget {
  const _MonthNavigator({
    required this.label,
    required this.canGoNext,
    required this.onPrev,
    required this.onNext,
    required this.theme,
    required this.semantic,
  });

  final String label;
  final bool canGoNext;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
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
            key: const Key('prev_month_button'),
            onPressed: onPrev,
            tooltip: '上个月',
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Center(
              child: Text(
                label,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          IconButton(
            key: const Key('next_month_button'),
            onPressed: canGoNext ? onNext : null,
            tooltip: '下个月',
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _MonthlyHeroCard extends StatelessWidget {
  const _MonthlyHeroCard({
    required this.summary,
    required this.masked,
    required this.theme,
    required this.semantic,
  });

  final MonthlySummary summary;
  final bool masked;
  final ThemeData theme;
  final SemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final netChangeColor = summary.netChangeCents > 0
        ? semantic.positive
        : (summary.netChangeCents < 0
            ? semantic.negative
            : theme.colorScheme.onSurfaceVariant);

    final netRatioText = summary.netChangeRatio == null
        ? '--'
        : '${summary.netChangeRatio! >= 0 ? '+' : ''}${(summary.netChangeRatio! * 100).toStringAsFixed(2)}%';

    final debtRatioText = summary.endDebtRatio == null
        ? '>100%'
        : '${(summary.endDebtRatio! * 100).toStringAsFixed(1)}%';

    final debtDelta = summary.debtRatioDelta;
    final debtDeltaText = debtDelta == null
        ? '--'
        : '${debtDelta >= 0 ? '+' : ''}${(debtDelta * 100).toStringAsFixed(1)}%';
    final debtDeltaColor = debtDelta == null || debtDelta == 0
        ? theme.colorScheme.onSurfaceVariant
        : (debtDelta < 0 ? semantic.positive : semantic.negative);

    return Container(
      key: const Key('monthly_summary_hero_card'),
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
              Text('月末净资产', style: theme.textTheme.labelMedium),
              const Spacer(),
              Text(
                '基期 ${summary.startRefDate} → ${summary.endRefDate}',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AmountText(
            summary.endNetWorthCents,
            masked: masked,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('本月净变化 ', style: theme.textTheme.bodySmall),
              AmountText(
                summary.netChangeCents,
                masked: masked,
                showPlusSign: true,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: netChangeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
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
          if (summary.isFirstMonthFallback) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '首月以首个快照日 ${summary.startRefDate} 为基准',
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
                        title: '月内峰值',
                        valueWidget: AmountText(
                          summary.peakNetWorthCents,
                          masked: masked,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: summary.peakDateKey,
                        theme: theme,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricTile(
                        title: '月内谷值',
                        valueWidget: AmountText(
                          summary.troughNetWorthCents,
                          masked: masked,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: summary.troughDateKey,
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
                        title: '月末负债率',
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
    required this.deltas,
    required this.masked,
    required this.theme,
    required this.semantic,
  });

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
          Text('账户变动排行', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          if (deltas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  '本月各账户余额暂无变动',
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
              Text(
                item.accountName,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
