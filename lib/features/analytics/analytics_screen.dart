import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/analytics/widgets/monthly_summary_tab.dart';
import 'package:clear_asset/features/analytics/widgets/payday_expense_tab.dart';
import 'package:clear_asset/features/analytics/widgets/trend_structure_tab.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Analytics Center hosting Trends & Structure, Monthly Summary, and Payday
/// Expense Estimator behind a top iOS sliding segmented control.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final masked = ref.watch(amountMaskedProvider);
    final hasExcludedAccounts = ref.watch(hasExcludedAccountsProvider);
    final includeExcluded = ref.watch(includeExcludedAccountsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '图表',
                        style: theme.textTheme.titleLarge,
                      ),
                      const Spacer(),
                      if (_selectedSegment != 2 && hasExcludedAccounts) ...[
                        _IncludeExcludedTogglePill(
                          selected: includeExcluded,
                          onTap: () => ref
                              .read(includeExcludedAccountsProvider.notifier)
                              .toggle(),
                        ),
                        const SizedBox(width: 4),
                      ],
                      IconButton(
                        key: const Key('analytics_eye_toggle_button'),
                        onPressed: () =>
                            ref.read(amountMaskedProvider.notifier).toggle(),
                        tooltip: masked ? '显示金额' : '隐藏金额',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          masked
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CupertinoSlidingSegmentedControl<int>(
                    groupValue: _selectedSegment,
                    backgroundColor: semantic.cardBorder,
                    thumbColor: semantic.cardBackground,
                    padding: const EdgeInsets.all(3),
                    children: const {
                      0: Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Text('走势与结构'),
                      ),
                      1: Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Text('总结'),
                      ),
                      2: Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Text('消费推算'),
                      ),
                    },
                    onValueChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedSegment = value);
                      }
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_selectedSegment) {
                0 => const TrendStructureTab(),
                1 => const MonthlySummaryTab(),
                _ => const PaydayExpenseTab(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _IncludeExcludedTogglePill extends StatelessWidget {
  const _IncludeExcludedTogglePill({
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final accent = theme.colorScheme.primary;

    return Semantics(
      button: true,
      toggled: selected,
      label: '包含未计入总资产的账户',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: InkWell(
          key: const Key('analytics_include_excluded_toggle'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: selected
                    ? accent.withValues(alpha: 0.14)
                    : semantic.cardBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? accent : theme.colorScheme.outline,
                  width: 1,
                ),
              ),
              child: Text(
                '含未计入',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontSize: 12,
                  color: selected ? accent : theme.colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
