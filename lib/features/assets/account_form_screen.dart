import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Outcome returned by [AccountFormScreen] when popped.
enum AccountFormResult {
  created,
  updated,
  archived,
  deleted,
}

/// Screen for creating, editing, archiving, or permanently deleting an account.
class AccountFormScreen extends ConsumerStatefulWidget {
  const AccountFormScreen({
    super.key,
    this.existingAccount,
    this.currentBalanceCents = 0,
  });

  final AccountRow? existingAccount;
  final int currentBalanceCents;

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _initialBalanceController;
  late AssetCategory _selectedCategory;
  late String _selectedIconKey;
  late int _selectedAccentColor;
  String? _nameError;
  String? _balanceError;
  bool _submitting = false;

  bool get _isEditing => widget.existingAccount != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAccount;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _initialBalanceController = TextEditingController();
    _selectedCategory = existing != null
        ? AssetCategory.fromStorage(existing.category)
        : AssetCategory.liquid;
    _selectedIconKey =
        existing?.iconKey ?? AccountIconRegistry.presets.first.iconKey;
    _selectedAccentColor = existing?.accentColor ??
        AccountIconRegistry.presets.first.defaultAccentColor;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _initialBalanceController.dispose();
    super.dispose();
  }

  void _showErrorSnackBar(String action, Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action失败：$error')),
    );
  }

  int _resolveCurrentBalanceCents() {
    final existing = widget.existingAccount;
    if (existing == null) return 0;
    final items = ref.read(activeAccountsWithBalancesProvider).value;
    if (items != null) {
      for (final item in items) {
        if (item.account.id == existing.id) {
          return item.balanceCents;
        }
      }
    }
    return widget.currentBalanceCents;
  }

  Future<void> _submit() async {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() => _nameError = '请输入账户名称');
      return;
    }

    int initialCents = 0;
    if (!_isEditing) {
      final rawBalance = _initialBalanceController.text.trim();
      if (rawBalance.isNotEmpty) {
        final parsed = MoneyParser.tryParseToCents(rawBalance);
        if (parsed == null) {
          setState(() => _balanceError = '请输入有效金额（非负且最多两位小数）');
          return;
        }
        initialCents = parsed;
      }
    }

    final existing = widget.existingAccount;
    if (existing != null) {
      final previousCategory = AssetCategory.fromStorage(existing.category);
      if (_selectedCategory != previousCategory) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('修改账户大类'),
            content: const Text(
              '修改账户大类将按新分类重新计算该账户的历史结构占比与净资产，是否继续？',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('继续保存'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) {
          return;
        }
      }
    }

    setState(() {
      _nameError = null;
      _balanceError = null;
      _submitting = true;
    });

    final accountRepo = ref.read(accountRepositoryProvider);
    final todayKey = ref.read(todayKeyProvider);
    try {
      if (existing == null) {
        await accountRepo.createAccount(
          name: trimmedName,
          category: _selectedCategory,
          iconKey: _selectedIconKey,
          accentColor: _selectedAccentColor,
          initialBalanceCents: initialCents,
          initialDateKey: initialCents > 0 ? todayKey : null,
          now: effectiveNowForDateKey(todayKey),
        );
        if (mounted) {
          Navigator.of(context).pop(AccountFormResult.created);
        }
      } else {
        await accountRepo.updateAccount(
          id: existing.id,
          name: trimmedName,
          category: _selectedCategory,
          iconKey: _selectedIconKey,
          accentColor: _selectedAccentColor,
        );
        if (mounted) {
          Navigator.of(context).pop(AccountFormResult.updated);
        }
      }
    } on Object catch (error) {
      _showErrorSnackBar('保存', error);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _confirmArchive() async {
    final existing = widget.existingAccount;
    if (existing == null) return;

    final balanceCents = _resolveCurrentBalanceCents();
    final isNonZero = balanceCents > 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('归档账户'),
        content: Text(
          isNonZero
              ? '当前账户仍有余额 ${MoneyParser.formatCents(balanceCents)}。归档将在今日写入清零快照并隐藏该账户，归档日之前的历史曲线不受影响。'
              : '归档后该账户将从首页隐藏，历史快照与变动记录仍保留。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isNonZero ? '清零并归档' : '确认归档'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    final todayKey = ref.read(todayKeyProvider);
    try {
      await ref.read(accountRepositoryProvider).archiveAccountWithZero(
            existing.id,
            archiveDateKey: todayKey,
            now: effectiveNowForDateKey(todayKey),
          );
      if (mounted) {
        Navigator.of(context).pop(AccountFormResult.archived);
      }
    } on Object catch (error) {
      _showErrorSnackBar('归档', error);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _confirmHardDelete() async {
    final existing = widget.existingAccount;
    if (existing == null) return;

    final semantic = SemanticColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('永久删除账户'),
        content: const Text(
          '永久删除将同时清除该账户的所有历史快照与变动记录，并导致历史资产走势重新计算。此操作不可恢复，确定继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: semantic.negative),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      await ref.read(accountRepositoryProvider).hardDeleteAccount(existing.id);
      if (mounted) {
        Navigator.of(context).pop(AccountFormResult.deleted);
      }
    } on Object catch (error) {
      _showErrorSnackBar('删除', error);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final groupedIcons = AccountIconRegistry.groupedPresets;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑账户' : '添加账户'),
      ),
      body: ListView(
        key: const Key('account_form_list'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          TextField(
            key: const Key('account_name_field'),
            controller: _nameController,
            decoration: InputDecoration(
              labelText: '账户名称',
              hintText: '例如：招商银行、微信、沪深300基金',
              errorText: _nameError,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onChanged: (_) {
              if (_nameError != null) {
                setState(() => _nameError = null);
              }
            },
          ),
          const SizedBox(height: 16),
          Text(
            '账户大类',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<AssetCategory>(
            key: const Key('category_selector'),
            showSelectedIcon: false,
            segments: [
              for (final category in AssetCategory.values)
                ButtonSegment<AssetCategory>(
                  value: category,
                  label: Text(category.displayName),
                ),
            ],
            selected: <AssetCategory>{_selectedCategory},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                setState(() => _selectedCategory = selection.first);
              }
            },
          ),
          if (!_isEditing) ...[
            const SizedBox(height: 16),
            TextField(
              key: const Key('account_initial_balance_field'),
              controller: _initialBalanceController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '初始余额 (¥，可选)',
                hintText: '0.00',
                prefixText: '¥ ',
                errorText: _balanceError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (_) {
                if (_balanceError != null) {
                  setState(() => _balanceError = null);
                }
              },
            ),
          ],
          const SizedBox(height: 20),
          Text(
            '选择图标',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: semantic.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: semantic.cardBorder, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in groupedIcons.entries) ...[
                  Text(
                    entry.key,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final preset in entry.value)
                        _IconPickerTile(
                          preset: preset,
                          selected: preset.iconKey == _selectedIconKey,
                          onTap: () => setState(() {
                            _selectedIconKey = preset.iconKey;
                            _selectedAccentColor = preset.defaultAccentColor;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('account_save_button'),
            onPressed: _submitting ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('保存'),
          ),
          if (_isEditing) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('account_archive_button'),
              onPressed: _submitting ? null : _confirmArchive,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('归档账户'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('account_delete_button'),
              onPressed: _submitting ? null : _confirmHardDelete,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                foregroundColor: semantic.negative,
              ),
              child: const Text('永久删除'),
            ),
          ],
        ],
      ),
    );
  }
}

class _IconPickerTile extends StatelessWidget {
  const _IconPickerTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AccountIconPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 66,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected
              ? theme.colorScheme.primary.withValues(alpha: 0.10)
              : Colors.transparent,
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AccountIcon(
              iconKey: preset.iconKey,
              fallbackName: preset.label,
              accentColor: preset.defaultAccentColor,
              size: 34,
            ),
            const SizedBox(height: 4),
            Text(
              preset.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
