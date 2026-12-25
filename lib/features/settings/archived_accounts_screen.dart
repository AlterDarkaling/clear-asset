import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Management page for archived accounts: restore to active list, inspect
/// historical edit logs, or permanently delete all account records.
class ArchivedAccountsScreen extends ConsumerWidget {
  const ArchivedAccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archivedAsync = ref.watch(archivedAccountsProvider);
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('已归档账户管理'),
      ),
      body: archivedAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('加载失败: $err')),
        data: (accounts) {
          if (accounts.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 48,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '暂无已归档账户',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '归档账户会保留历史资产快照与变动记录，可随时在此恢复启用。',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            key: const Key('archived_accounts_list'),
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: accounts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _ArchivedAccountCard(
              account: accounts[index],
              semantic: semantic,
            ),
          );
        },
      ),
    );
  }
}

class _ArchivedAccountCard extends ConsumerWidget {
  const _ArchivedAccountCard({
    required this.account,
    required this.semantic,
  });

  final AccountRow account;
  final SemanticColors semantic;

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(accountRepositoryProvider).restoreAccount(account.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('已恢复启用「${account.name}」')),
          );
      }
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('恢复失败：$error')),
        );
      }
    }
  }

  Future<void> _hardDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('永久删除账户'),
        content: Text(
          '永久删除「${account.name}」将同时清除该账户的所有历史快照与变动记录，并导致历史资产走势重新计算。此操作不可恢复，确定继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const Key('confirm_hard_delete_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(accountRepositoryProvider).hardDeleteAccount(account.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('已永久删除「${account.name}」')),
          );
      }
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除失败：$error')),
        );
      }
    }
  }

  Future<void> _showLogs(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ArchivedEditLogsSheet(account: account),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final category = AssetCategory.fromStorage(account.category);
    final categoryColor = semantic.forCategory(category);
    final archivedDate = account.archivedAt ?? '--';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AccountIcon(
                iconKey: account.iconKey,
                fallbackName: account.name,
                accentColor: account.accentColor,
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
                            account.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            category.displayName,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: categoryColor,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '归档日期：$archivedDate',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: semantic.cardBorder),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  key: Key('view_logs_${account.id}'),
                  onPressed: () => _showLogs(context),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('变动记录'),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      key: Key('hard_delete_${account.id}'),
                      onPressed: () => _hardDelete(context, ref),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('永久删除'),
                    ),
                    FilledButton.tonalIcon(
                      key: Key('restore_account_${account.id}'),
                      onPressed: () => _restore(context, ref),
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: const Text('恢复启用'),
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

class _ArchivedEditLogsSheet extends ConsumerWidget {
  const _ArchivedEditLogsSheet({required this.account});

  final AccountRow account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final masked = ref.watch(amountMaskedProvider);
    final logsAsync = ref.watch(accountEditLogsProvider(account.id));

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: FrostedContainer(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${account.name} · 变动记录',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Flexible(
              child: logsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('记录加载失败: $err'),
                data: (logs) {
                  if (logs.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          '暂无变动记录',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: logs.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 12, color: semantic.cardBorder),
                    itemBuilder: (context, index) {
                      final log = logs[index];
                      final diff = log.newCents - log.previousCents;
                      final diffColor = diff > 0
                          ? semantic.positive
                          : (diff < 0
                              ? semantic.negative
                              : theme.colorScheme.onSurfaceVariant);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 84,
                            child: Text(
                              log.recordDate,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  masked
                                      ? '${AmountText.maskedPlaceholder} → ${AmountText.maskedPlaceholder}'
                                      : '${MoneyParser.formatCents(log.previousCents)} → ${MoneyParser.formatCents(log.newCents)}',
                                  semanticsLabel: masked ? '变动金额已隐藏' : null,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurface,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                if (log.note != null &&
                                    log.note!.trim().isNotEmpty)
                                  Text(
                                    log.note!,
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            masked
                                ? AmountText.maskedPlaceholder
                                : MoneyParser.formatCents(diff, showPlusSign: true),
                            semanticsLabel: masked ? '差额已隐藏' : null,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: diffColor,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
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
