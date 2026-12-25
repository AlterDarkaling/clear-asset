import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/excluded_badge.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/assets/account_category_picker_screen.dart';
import 'package:clear_asset/features/assets/account_form_screen.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/assets/balance_edit_sheet.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Home screen displaying Net Worth summary and macro-grouped active accounts.
class AssetsHomeScreen extends ConsumerWidget {
  const AssetsHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valuationAsync = ref.watch(currentPortfolioValuationProvider);
    final accountsAsync = ref.watch(activeAccountsWithBalancesProvider);
    final masked = ref.watch(amountMaskedProvider);
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _buildBody(
          context: context,
          ref: ref,
          valuationAsync: valuationAsync,
          accountsAsync: accountsAsync,
          masked: masked,
          theme: theme,
          semantic: semantic,
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required WidgetRef ref,
    required AsyncValue<PortfolioValuation> valuationAsync,
    required AsyncValue<List<AccountWithBalance>> accountsAsync,
    required bool masked,
    required ThemeData theme,
    required SemanticColors semantic,
  }) {
    if (valuationAsync.hasError) {
      return Center(child: Text('加载失败: ${valuationAsync.error}'));
    }
    if (accountsAsync.hasError) {
      return Center(child: Text('加载失败: ${accountsAsync.error}'));
    }

    final valuation = valuationAsync.value;
    final accounts = accountsAsync.value;
    if (valuation == null || accounts == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final grouped = <AssetCategory, List<AccountWithBalance>>{
      for (final cat in AssetCategory.values) cat: <AccountWithBalance>[],
    };
    for (final item in accounts) {
      grouped[item.category]!.add(item);
    }

    return ListView(
      key: const Key('assets_home_list'),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        112 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _HeroNetWorthCard(
          valuation: valuation,
          masked: masked,
          onToggleMask: () => ref.read(amountMaskedProvider.notifier).toggle(),
          onAddAccount: () => _openAddAccount(context),
          onReorderAccounts: accounts.isNotEmpty
              ? () => _openReorderSheet(context, accounts)
              : null,
        ),
        const SizedBox(height: 20),
        if (accounts.isEmpty)
          _EmptyAccountsCard(
            semantic: semantic,
            onAddAccount: () => _openAddAccount(context),
          )
        else
          for (final category in AssetCategory.values)
            if (grouped[category]!.isNotEmpty) ...[
              _CategorySection(
                category: category,
                items: grouped[category]!,
                masked: masked,
                semantic: semantic,
                theme: theme,
              ),
              const SizedBox(height: 16),
            ],
      ],
    );
  }

  Future<void> _openAddAccount(BuildContext context) async {
    await Navigator.of(context).push<AccountFormResult>(
      MaterialPageRoute<AccountFormResult>(
        builder: (_) => const AccountCategoryPickerScreen(),
      ),
    );
  }

  Future<void> _openReorderSheet(
    BuildContext context,
    List<AccountWithBalance> accounts,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AccountReorderSheet(accounts: accounts),
    );
  }
}

class _HeroNetWorthCard extends StatelessWidget {
  const _HeroNetWorthCard({
    required this.valuation,
    required this.masked,
    required this.onToggleMask,
    required this.onAddAccount,
    this.onReorderAccounts,
  });

  final PortfolioValuation valuation;
  final bool masked;
  final VoidCallback onToggleMask;
  final VoidCallback onAddAccount;
  final VoidCallback? onReorderAccounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    return Container(
      key: const Key('net_worth_card'),
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 20),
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
              Text(
                '净资产',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const Key('eye_toggle_button'),
                onPressed: onToggleMask,
                tooltip: masked ? '显示金额' : '隐藏金额',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  masked
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (onReorderAccounts != null) ...[
                IconButton(
                  key: const Key('reorder_accounts_button'),
                  onPressed: onReorderAccounts,
                  tooltip: '账户排序',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.08),
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
                  icon: const Icon(Icons.swap_vert_rounded, size: 20),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                key: const Key('add_account_button'),
                onPressed: onAddAccount,
                tooltip: '添加账户',
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  backgroundColor:
                      theme.colorScheme.primary.withValues(alpha: 0.10),
                  foregroundColor: theme.colorScheme.primary,
                ),
                icon: const Icon(Icons.add_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AmountText(
            valuation.netWorthCents,
            masked: masked,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryMetricColumn(
                      label: '总资产',
                      cents: valuation.totalAssetCents,
                      masked: masked,
                      theme: theme,
                    ),
                  ),
                  VerticalDivider(
                    width: 24,
                    thickness: 1,
                    color: semantic.cardBorder,
                  ),
                  Expanded(
                    child: _SummaryMetricColumn(
                      label: '负债',
                      cents: valuation.totalLiabilityCents,
                      masked: masked,
                      theme: theme,
                    ),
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

class _SummaryMetricColumn extends StatelessWidget {
  const _SummaryMetricColumn({
    required this.label,
    required this.cents,
    required this.masked,
    required this.theme,
  });

  final String label;
  final int cents;
  final bool masked;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        AmountText(
          cents,
          masked: masked,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.category,
    required this.items,
    required this.masked,
    required this.semantic,
    required this.theme,
  });

  final AssetCategory category;
  final List<AccountWithBalance> items;
  final bool masked;
  final SemanticColors semantic;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final subtotalCents = items.fold<int>(
      0,
      (sum, item) =>
          item.account.includeInTotal ? sum + item.balanceCents : sum,
    );
    final categoryColor = semantic.forCategory(category);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: categoryColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                category.displayName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              AmountText(
                subtotalCents,
                masked: masked,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: semantic.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: semantic.cardBorder, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                _AccountListRow(
                  item: items[i],
                  masked: masked,
                  theme: theme,
                  onTap: () => BalanceEditSheet.show(
                    context,
                    account: items[i].account,
                    currentBalanceCents: items[i].balanceCents,
                  ),
                ),
                if (i < items.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 64,
                    color: semantic.cardBorder,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountListRow extends StatelessWidget {
  const _AccountListRow({
    required this.item,
    required this.masked,
    required this.theme,
    required this.onTap,
  });

  final AccountWithBalance item;
  final bool masked;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              AccountIcon(
                iconKey: item.account.iconKey,
                fallbackName: item.account.name,
                accentColor: item.account.accentColor,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.account.name,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!item.account.includeInTotal) ...[
                      const SizedBox(width: 6),
                      ExcludedBadge(
                        key: Key('excluded_badge_${item.account.id}'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AmountText(
                item.balanceCents,
                masked: masked,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAccountsCard extends StatelessWidget {
  const _EmptyAccountsCard({
    required this.semantic,
    required this.onAddAccount,
  });

  final SemanticColors semantic;
  final VoidCallback onAddAccount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 36,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text('暂无活跃账户', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            '添加一个银行卡、微信、支付宝或理财账户开始记录每日快照',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAddAccount,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('添加第一个账户'),
          ),
        ],
      ),
    );
  }
}

class _AccountReorderSheet extends ConsumerStatefulWidget {
  const _AccountReorderSheet({required this.accounts});

  final List<AccountWithBalance> accounts;

  @override
  ConsumerState<_AccountReorderSheet> createState() =>
      _AccountReorderSheetState();
}

class _AccountReorderSheetState extends ConsumerState<_AccountReorderSheet> {
  late final Map<AssetCategory, List<AccountWithBalance>> _grouped;
  late final List<AssetCategory> _availableCategories;
  late AssetCategory _selectedCategory;

  @override
  void initState() {
    super.initState();
    _grouped = {
      for (final cat in AssetCategory.values) cat: <AccountWithBalance>[],
    };
    for (final item in widget.accounts) {
      _grouped[item.category]!.add(item);
    }
    _availableCategories = [
      for (final cat in AssetCategory.values)
        if (_grouped[cat]!.isNotEmpty) cat,
    ];
    _selectedCategory = _availableCategories.first;
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final list = _grouped[_selectedCategory]!;
    if (newIndex == oldIndex) return;

    setState(() {
      final moved = list.removeAt(oldIndex);
      list.insert(newIndex, moved);
    });

    final orderedIds = [
      for (final cat in AssetCategory.values)
        for (final item in _grouped[cat]!) item.account.id,
    ];
    try {
      await ref.read(accountRepositoryProvider).reorderAccounts(orderedIds);
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存排序失败：$error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final items = _grouped[_selectedCategory]!;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: FrostedContainer(
        key: const Key('account_reorder_sheet'),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('调整账户排序', style: theme.textTheme.titleLarge),
                  const Spacer(),
                  TextButton(
                    key: const Key('reorder_done_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('完成'),
                  ),
                ],
              ),
              if (_availableCategories.length > 1) ...[
                const SizedBox(height: 8),
                SegmentedButton<AssetCategory>(
                  key: const Key('reorder_category_selector'),
                  showSelectedIcon: false,
                  segments: [
                    for (final cat in _availableCategories)
                      ButtonSegment<AssetCategory>(
                        value: cat,
                        label: Text(cat.displayName),
                      ),
                  ],
                  selected: {_selectedCategory},
                  onSelectionChanged: (selection) {
                    setState(() => _selectedCategory = selection.first);
                  },
                ),
              ],
              const SizedBox(height: 8),
              Text(
                '按住右侧手柄上下拖动即可调整展示顺序',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ReorderableListView.builder(
                  key: ValueKey('reorder_list_${_selectedCategory.storageValue}'),
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  itemCount: items.length,
                  onReorderItem: _onReorder,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Semantics(
                      key: ValueKey(item.account.id),
                      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
                        if (index > 0)
                          const CustomSemanticsAction(label: '上移'): () =>
                              _onReorder(index, index - 1),
                        if (index < items.length - 1)
                          const CustomSemanticsAction(label: '下移'): () =>
                              _onReorder(index, index + 1),
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: semantic.cardBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: semantic.cardBorder),
                        ),
                        child: ListTile(
                          leading: AccountIcon(
                            iconKey: item.account.iconKey,
                            fallbackName: item.account.name,
                            accentColor: item.account.accentColor,
                            size: 32,
                          ),
                          title: Text(
                            item.account.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: '上移 ${item.account.name}',
                                onPressed: index > 0
                                    ? () => _onReorder(index, index - 1)
                                    : null,
                                icon: const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                tooltip: '下移 ${item.account.name}',
                                onPressed: index < items.length - 1
                                    ? () => _onReorder(index, index + 1)
                                    : null,
                                icon: const Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 18,
                                ),
                              ),
                              ReorderableDragStartListener(
                                index: index,
                                child: Semantics(
                                  label: '拖动以排序 ${item.account.name}',
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Icon(
                                      Icons.drag_handle_rounded,
                                      key: Key(
                                        'reorder_handle_${item.account.id}',
                                      ),
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
