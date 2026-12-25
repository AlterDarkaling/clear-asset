import 'dart:math' as math;

import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/excluded_badge.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Tab 1 of Analytics Center: interactive trend line, macro structure donut,
/// monthly stacked bars, and account balance ranking.
class TrendStructureTab extends ConsumerStatefulWidget {
  const TrendStructureTab({super.key});

  @override
  ConsumerState<TrendStructureTab> createState() => _TrendStructureTabState();
}

class _TrendStructureTabState extends ConsumerState<TrendStructureTab> {
  int? _touchedSpotIndex;

  @override
  Widget build(BuildContext context) {
    final metric = ref.watch(selectedTrendMetricProvider);
    final range = ref.watch(selectedTrendRangeProvider);
    final masked = ref.watch(amountMaskedProvider);
    final trendAsync = ref.watch(trendSeriesProvider);
    final valuationAsync = ref.watch(trendPortfolioValuationProvider);
    final stackAsync = ref.watch(monthlyCategoryEvolutionProvider);
    final rankingAsync = ref.watch(accountRankingProvider);

    if (trendAsync.hasError) {
      return Center(child: Text('加载失败: ${trendAsync.error}'));
    }
    if (valuationAsync.hasError) {
      return Center(child: Text('加载失败: ${valuationAsync.error}'));
    }
    if (stackAsync.hasError) {
      return Center(child: Text('加载失败: ${stackAsync.error}'));
    }
    if (rankingAsync.hasError) {
      return Center(child: Text('加载失败: ${rankingAsync.error}'));
    }

    final points = trendAsync.value;
    final valuation = valuationAsync.value;
    final stackPoints = stackAsync.value;
    final ranking = rankingAsync.value;

    if (points == null ||
        valuation == null ||
        stackPoints == null ||
        ranking == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      key: const Key('trend_structure_list'),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        112 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _TrendLineChartCard(
          metric: metric,
          range: range,
          points: points,
          masked: masked,
          touchedIndex: _touchedSpotIndex,
          onSelectMetric: (next) {
            setState(() => _touchedSpotIndex = null);
            ref.read(selectedTrendMetricProvider.notifier).select(next);
          },
          onSelectRange: (next) {
            setState(() => _touchedSpotIndex = null);
            ref.read(selectedTrendRangeProvider.notifier).select(next);
          },
          onTouchIndexChanged: (idx) {
            if (_touchedSpotIndex != idx) {
              setState(() => _touchedSpotIndex = idx);
            }
          },
        ),
        const SizedBox(height: 16),
        _MacroStructurePieCard(
          metric: metric,
          valuation: valuation,
          ranking: ranking,
          masked: masked,
        ),
        const SizedBox(height: 16),
        _MonthlyStackedBarCard(
          points: stackPoints,
          masked: masked,
        ),
        const SizedBox(height: 16),
        _AccountRankingCard(
          metric: metric,
          items: ranking,
          masked: masked,
        ),
      ],
    );
  }
}

class _AnalyticsCard extends StatelessWidget {
  const _AnalyticsCard({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final semantic = SemanticColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: child,
    );
  }
}

class _TrendLineChartCard extends StatelessWidget {
  const _TrendLineChartCard({
    required this.metric,
    required this.range,
    required this.points,
    required this.masked,
    required this.touchedIndex,
    required this.onSelectMetric,
    required this.onSelectRange,
    required this.onTouchIndexChanged,
  });

  final TrendMetric metric;
  final TrendRange range;
  final List<TrendPoint> points;
  final bool masked;
  final int? touchedIndex;
  final ValueChanged<TrendMetric> onSelectMetric;
  final ValueChanged<TrendRange> onSelectRange;
  final ValueChanged<int?> onTouchIndexChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final lineColor = switch (metric) {
      TrendMetric.netWorth => theme.colorScheme.primary,
      TrendMetric.totalAsset => semantic.liquid,
      TrendMetric.totalLiability => semantic.liability,
    };

    final safeTouchedIndex = (touchedIndex != null &&
            touchedIndex! >= 0 &&
            touchedIndex! < points.length)
        ? touchedIndex
        : null;

    return _AnalyticsCard(
      key: const Key('trend_chart_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final item in TrendMetric.values) ...[
                _MetricPill(
                  label: item.displayName,
                  selected: item == metric,
                  accentColor: switch (item) {
                    TrendMetric.netWorth => theme.colorScheme.primary,
                    TrendMetric.totalAsset => semantic.liquid,
                    TrendMetric.totalLiability => semantic.liability,
                  },
                  onTap: () => onSelectMetric(item),
                ),
                if (item != TrendMetric.values.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('trend_range_bar'),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: semantic.cardBorder,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                for (final item in TrendRange.values)
                  Expanded(
                    child: InkWell(
                      key: Key('range_segment_${item.name}'),
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => onSelectRange(item),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: item == range
                              ? semantic.cardBackground
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: item == range
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          item.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: item == range
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: item == range
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (points.isEmpty)
            const SizedBox(
              height: 180,
              child: Center(
                child: Text('暂无资产快照，记录账户余额后即可查看趋势'),
              ),
            )
          else ...[
            SizedBox(
              height: 220,
              child: Stack(
                children: [
                  _buildLineChart(
                    context: context,
                    theme: theme,
                    semantic: semantic,
                    lineColor: lineColor,
                    safeTouchedIndex: safeTouchedIndex,
                  ),
                  if (safeTouchedIndex != null)
                    Align(
                      alignment: safeTouchedIndex >= points.length / 2
                          ? Alignment.topLeft
                          : Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 62,
                          right: 8,
                          top: 4,
                        ),
                        child: _TrendFloatingTooltip(
                          point: points[safeTouchedIndex],
                          metric: metric,
                          masked: masked,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (points.length == 1) ...[
              const SizedBox(height: 8),
              Text(
                '仅 1 天数据，继续记录后将呈现连续曲线',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildLineChart({
    required BuildContext context,
    required ThemeData theme,
    required SemanticColors semantic,
    required Color lineColor,
    required int? safeTouchedIndex,
  }) {
    final spots = <FlSpot>[
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].valueCents / 100.0),
    ];
    final bounds = computeSafeYBounds(spots.map((s) => s.y));
    final isSinglePoint = spots.length == 1;
    final minX = isSinglePoint ? -0.5 : 0.0;
    final maxX = isSinglePoint ? 0.5 : (spots.length - 1).toDouble();
    final yInterval = math.max(1.0, (bounds.maxY - bounds.minY) / 4);

    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: bounds.minY,
        maxY: bounds.maxY,
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yInterval,
          getDrawingHorizontalLine: (_) => FlLine(
            color: semantic.cardBorder,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(
          verticalLines: [
            if (safeTouchedIndex != null)
              VerticalLine(
                x: safeTouchedIndex.toDouble(),
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                strokeWidth: 1,
                dashArray: const [4, 4],
              ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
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
              reservedSize: 24,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if ((value - idx).abs() > 0.01 ||
                    idx < 0 ||
                    idx >= points.length) {
                  return const SizedBox.shrink();
                }
                if (!_shouldShowBottomLabel(idx, points.length)) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    _formatXAxisDate(points[idx].dateKey, range),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: false,
          touchSpotThreshold: double.infinity,
          touchCallback: (event, response) {
            if (event is FlTapDownEvent ||
                event is FlPanDownEvent ||
                event is FlPanUpdateEvent ||
                event is FlLongPressStart ||
                event is FlLongPressMoveUpdate) {
              final spotsHit = response?.lineBarSpots;
              if (spotsHit != null && spotsHit.isNotEmpty) {
                onTouchIndexChanged(spotsHit.first.spotIndex);
              } else if (event is FlTapDownEvent) {
                onTouchIndexChanged(null);
              }
            }
          },
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: spots.length > 2,
            preventCurveOverShooting: true,
            color: lineColor,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              checkToShowDot: (spot, _) =>
                  isSinglePoint || spot.x.round() == safeTouchedIndex,
              getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                radius: spot.x.round() == safeTouchedIndex ? 4.5 : 3.5,
                color: lineColor,
                strokeWidth: 2,
                strokeColor: semantic.cardBackground,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  lineColor.withValues(alpha: 0.22),
                  lineColor.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _shouldShowBottomLabel(int index, int count) {
    if (count <= 4) return true;
    if (index == 0 || index == count - 1) return true;
    final step = (count / 3).ceil();
    return index % step == 0 && (count - 1 - index) >= (step ~/ 2 + 1);
  }

  static String _formatXAxisDate(String dateKey, TrendRange range) {
    return switch (range) {
      TrendRange.monthly => dateKey.substring(2, 7),
      TrendRange.yearly => dateKey.substring(0, 4),
      _ => dateKey.substring(5),
    };
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: 0.14)
              : theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? accentColor : semantic.cardBorder,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? accentColor : theme.colorScheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _TrendFloatingTooltip extends StatelessWidget {
  const _TrendFloatingTooltip({
    required this.point,
    required this.metric,
    required this.masked,
  });

  final TrendPoint point;
  final TrendMetric metric;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final delta = point.deltaFromPreviousCents;

    Color? deltaColor;
    if (delta != null && delta != 0) {
      if (metric == TrendMetric.totalLiability) {
        deltaColor = delta < 0 ? semantic.positive : semantic.negative;
      } else {
        deltaColor = delta > 0 ? semantic.positive : semantic.negative;
      }
    }

    return FrostedContainer(
      borderRadius: BorderRadius.circular(12),
      sigma: 14,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            point.dateKey,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
          const SizedBox(height: 2),
          AmountText(
            point.valueCents,
            masked: masked,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (delta != null) ...[
            const SizedBox(height: 2),
            Text(
              masked
                  ? '较上期 ${AmountText.maskedPlaceholder}'
                  : '较上期 ${MoneyParser.formatCents(delta, showPlusSign: true)}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: deltaColor ?? theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroStructurePieCard extends StatelessWidget {
  const _MacroStructurePieCard({
    required this.metric,
    required this.valuation,
    required this.ranking,
    required this.masked,
  });

  final TrendMetric metric;
  final PortfolioValuation valuation;
  final List<AccountBalanceRankItem> ranking;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final isLiability = metric == TrendMetric.totalLiability;
    final isNetWorth = metric == TrendMetric.netWorth;

    final entries = <_PieSliceEntry>[];
    if (isLiability) {
      final total = valuation.totalLiabilityCents;
      if (total > 0) {
        final palette = [
          semantic.liability,
          theme.colorScheme.primary,
          semantic.investment,
          semantic.liquid,
        ];
        for (var i = 0; i < ranking.length; i++) {
          final item = ranking[i];
          if (item.balanceCents <= 0) continue;
          entries.add(
            _PieSliceEntry(
              label: item.accountName,
              cents: item.balanceCents,
              ratio: item.shareRatio,
              color: palette[i % palette.length],
            ),
          );
        }
      }
    } else if (isNetWorth) {
      final grossTotal =
          valuation.totalAssetCents + valuation.totalLiabilityCents;
      if (grossTotal > 0) {
        if (valuation.totalLiquidCents > 0) {
          entries.add(
            _PieSliceEntry(
              label: AssetCategory.liquid.displayName,
              cents: valuation.totalLiquidCents,
              ratio: valuation.totalLiquidCents / grossTotal,
              color: semantic.liquid,
            ),
          );
        }
        if (valuation.totalInvestmentCents > 0) {
          entries.add(
            _PieSliceEntry(
              label: AssetCategory.investment.displayName,
              cents: valuation.totalInvestmentCents,
              ratio: valuation.totalInvestmentCents / grossTotal,
              color: semantic.investment,
            ),
          );
        }
        if (valuation.totalLiabilityCents > 0) {
          entries.add(
            _PieSliceEntry(
              label: AssetCategory.liability.displayName,
              cents: valuation.totalLiabilityCents,
              ratio: valuation.totalLiabilityCents / grossTotal,
              color: semantic.liability,
            ),
          );
        }
      }
    } else {
      final total = valuation.totalAssetCents;
      if (total > 0) {
        if (valuation.totalLiquidCents > 0) {
          entries.add(
            _PieSliceEntry(
              label: AssetCategory.liquid.displayName,
              cents: valuation.totalLiquidCents,
              ratio: valuation.totalLiquidCents / total,
              color: semantic.liquid,
            ),
          );
        }
        if (valuation.totalInvestmentCents > 0) {
          entries.add(
            _PieSliceEntry(
              label: AssetCategory.investment.displayName,
              cents: valuation.totalInvestmentCents,
              ratio: valuation.totalInvestmentCents / total,
              color: semantic.investment,
            ),
          );
        }
      }
    }

    final centerTitle = isLiability
        ? '总负债'
        : (isNetWorth ? '净资产' : '总资产');
    final centerCents = isLiability
        ? valuation.totalLiabilityCents
        : (isNetWorth ? valuation.netWorthCents : valuation.totalAssetCents);
    final cardTitle = isLiability
        ? '负债结构'
        : (isNetWorth ? '资产与负债结构' : '资产结构');

    return _AnalyticsCard(
      key: const Key('macro_structure_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            cardTitle,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            SizedBox(
              height: 120,
              child: Center(
                child: Text(
                  isLiability ? '当前无负债账户' : '暂无正资产分布数据',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 144,
                  height: 144,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          centerSpaceRadius: 42,
                          sectionsSpace: 2,
                          startDegreeOffset: -90,
                          borderData: FlBorderData(show: false),
                          sections: [
                            for (final entry in entries)
                              PieChartSectionData(
                                value: entry.cents.toDouble(),
                                color: entry.color,
                                radius: 22,
                                showTitle: false,
                              ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 76,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                centerTitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              AmountText(
                                centerCents,
                                masked: masked,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < entries.length; i++) ...[
                        _PieLegendRow(
                          entry: entries[i],
                          masked: masked,
                        ),
                        if (i < entries.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PieSliceEntry {
  const _PieSliceEntry({
    required this.label,
    required this.cents,
    required this.ratio,
    required this.color,
  });

  final String label;
  final int cents;
  final double ratio;
  final Color color;
}

class _PieLegendRow extends StatelessWidget {
  const _PieLegendRow({
    required this.entry,
    required this.masked,
  });

  final _PieSliceEntry entry;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: entry.color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${(entry.ratio * 100).toStringAsFixed(1)}%',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              AmountText(
                entry.cents,
                masked: masked,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthlyStackedBarCard extends StatelessWidget {
  const _MonthlyStackedBarCard({
    required this.points,
    required this.masked,
  });

  final List<MonthlyCategoryStackPoint> points;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    final hasAnyLiability = points.any((p) => p.liabilityCents > 0);
    final totalsYuan = [
      for (final p in points)
        math.max(
          (p.liquidCents + p.investmentCents) / 100.0,
          p.liabilityCents / 100.0,
        ),
    ];
    final bounds = computeSafeYBounds(totalsYuan, includeZero: true);
    final yInterval = math.max(1.0, (bounds.maxY - bounds.minY) / 4);

    return _AnalyticsCard(
      key: const Key('monthly_stacked_chart_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('资产与负债演进', style: theme.textTheme.titleMedium),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ColorLegendDot(
                    color: semantic.liquid,
                    label: AssetCategory.liquid.displayName,
                  ),
                  _ColorLegendDot(
                    color: semantic.investment,
                    label: AssetCategory.investment.displayName,
                  ),
                  if (hasAnyLiability)
                    _ColorLegendDot(
                      color: semantic.liability,
                      label: AssetCategory.liability.displayName,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (points.isEmpty)
            const SizedBox(
              height: 140,
              child: Center(child: Text('暂无月度演进数据')),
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
                        final point = points[groupIndex];
                        final liquidStr = masked
                            ? AmountText.maskedPlaceholder
                            : MoneyParser.formatCents(point.liquidCents);
                        final investStr = masked
                            ? AmountText.maskedPlaceholder
                            : MoneyParser.formatCents(point.investmentCents);
                        final debtLine = point.liabilityCents > 0
                            ? '\n负债: ${masked ? AmountText.maskedPlaceholder : MoneyParser.formatCents(point.liabilityCents)}'
                            : '';
                        return BarTooltipItem(
                          '${point.monthKey}\n'
                          '流动: $liquidStr\n'
                          '投资: $investStr'
                          '$debtLine',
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
                          if (points.length > 6 && idx.isOdd && idx != points.length - 1) {
                            return const SizedBox.shrink();
                          }
                          final monthStr = points[idx].monthKey.substring(5);
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              '$monthStr月',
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
                      _buildStackedGroup(
                        index: i,
                        point: points[i],
                        liquidColor: semantic.liquid,
                        investmentColor: semantic.investment,
                        liabilityColor: semantic.liability,
                        showLiabilityRod: hasAnyLiability,
                        barWidth: points.length <= 6
                            ? (hasAnyLiability ? 14 : 18)
                            : (hasAnyLiability ? 9 : 12),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  BarChartGroupData _buildStackedGroup({
    required int index,
    required MonthlyCategoryStackPoint point,
    required Color liquidColor,
    required Color investmentColor,
    required Color liabilityColor,
    required bool showLiabilityRod,
    required double barWidth,
  }) {
    final liquidYuan = point.liquidCents / 100.0;
    final investYuan = point.investmentCents / 100.0;
    final totalYuan = liquidYuan + investYuan;
    final liabilityYuan = point.liabilityCents / 100.0;
    return BarChartGroupData(
      x: index,
      barsSpace: showLiabilityRod ? 3 : 0,
      barRods: [
        BarChartRodData(
          toY: totalYuan,
          width: barWidth,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          rodStackItems: [
            BarChartRodStackItem(0, liquidYuan, liquidColor),
            BarChartRodStackItem(liquidYuan, totalYuan, investmentColor),
          ],
        ),
        if (showLiabilityRod)
          BarChartRodData(
            toY: liabilityYuan,
            width: math.max(6.0, barWidth * 0.72),
            color: liabilityColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
      ],
    );
  }
}

class _ColorLegendDot extends StatelessWidget {
  const _ColorLegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _AccountRankingCard extends StatelessWidget {
  const _AccountRankingCard({
    required this.metric,
    required this.items,
    required this.masked,
  });

  final TrendMetric metric;
  final List<AccountBalanceRankItem> items;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final isLiability = metric == TrendMetric.totalLiability;
    final title = switch (metric) {
      TrendMetric.netWorth => '账户排行',
      TrendMetric.totalAsset => '资产账户排行',
      TrendMetric.totalLiability => '负债账户排行',
    };

    return _AnalyticsCard(
      key: const Key('account_ranking_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  isLiability ? '当前无负债账户' : '暂无账户数据',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  _AccountRankRow(
                    item: items[i],
                    barColor: semantic.forCategory(items[i].category),
                    showSignedLiability: metric == TrendMetric.netWorth,
                    masked: masked,
                  ),
                  if (i < items.length - 1) const SizedBox(height: 12),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _AccountRankRow extends StatelessWidget {
  const _AccountRankRow({
    required this.item,
    required this.barColor,
    required this.showSignedLiability,
    required this.masked,
  });

  final AccountBalanceRankItem item;
  final Color barColor;
  final bool showSignedLiability;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final ratio = item.shareRatio.clamp(0.0, 1.0);
    final isNegDisplay =
        showSignedLiability && item.category == AssetCategory.liability;
    final displayCents = isNegDisplay ? -item.balanceCents : item.balanceCents;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AccountIcon(
              iconKey: item.iconKey,
              fallbackName: item.accountName,
              accentColor: item.accentColor,
              size: 32,
            ),
            const SizedBox(width: 10),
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
                    item.category.displayName,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AmountText(
                  displayCents,
                  masked: masked,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isNegDisplay ? semantic.liability : null,
                  ),
                ),
                Text(
                  '${(ratio * 100).toStringAsFixed(1)}%',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 6,
            width: double.infinity,
            color: barColor.withValues(alpha: 0.12),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: barColor.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
