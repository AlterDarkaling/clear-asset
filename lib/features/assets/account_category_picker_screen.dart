import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/features/assets/account_form_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Selected account category & icon template returned by
/// [AccountCategoryPickerScreen].
@immutable
class PickedAccountTemplate {
  const PickedAccountTemplate({
    required this.preset,
    required this.category,
    required this.suggestedName,
  });

  final AccountIconPreset preset;
  final AssetCategory category;
  final String suggestedName;
}

/// Qianji-style two-step asset category grid screen.
///
/// Shows top-level presets grouped by our 3 macro categories
/// (`流动资金` / `投资理财` / `负债`), keeping individual banks nested inside a
/// searchable sub-sheet triggered only when tapping `银行卡` or `信用卡`.
class AccountCategoryPickerScreen extends StatelessWidget {
  const AccountCategoryPickerScreen({
    super.key,
    this.pickOnly = false,
  });

  /// When `true`, returns the [PickedAccountTemplate] via `Navigator.pop`.
  /// When `false` (default), navigates straight to [AccountFormScreen] to
  /// create the account.
  final bool pickOnly;

  Future<void> _handlePresetTap(
    BuildContext context,
    AccountIconPreset preset,
  ) async {
    PickedAccountTemplate? picked;

    if (preset.opensBankSubPicker) {
      final forCreditCard = preset.iconKey == 'credit_card';
      picked = await showModalBottomSheet<PickedAccountTemplate>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _BankSubPickerSheet(forCreditCard: forCreditCard),
      );
    } else {
      picked = PickedAccountTemplate(
        preset: preset,
        category: preset.defaultCategory,
        suggestedName: preset.label,
      );
    }

    if (picked == null || !context.mounted) return;

    if (pickOnly) {
      Navigator.of(context).pop(picked);
      return;
    }

    final result = await Navigator.of(context).push<AccountFormResult>(
      MaterialPageRoute<AccountFormResult>(
        builder: (_) => AccountFormScreen(initialTemplate: picked),
      ),
    );
    if (result != null && context.mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('选择资产分类'),
      ),
      body: ListView(
        key: const Key('category_picker_list'),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          for (final category in AssetCategory.values) ...[
            _CategoryGroupCard(
              title: category.displayName,
              presets: AccountIconRegistry.topLevelPresetsFor(category),
              semantic: semantic,
              theme: theme,
              onSelect: (preset) => _handlePresetTap(context, preset),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _CategoryGroupCard extends StatelessWidget {
  const _CategoryGroupCard({
    required this.title,
    required this.presets,
    required this.semantic,
    required this.theme,
    required this.onSelect,
  });

  final String title;
  final List<AccountIconPreset> presets;
  final SemanticColors semantic;
  final ThemeData theme;
  final ValueChanged<AccountIconPreset> onSelect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: semantic.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: semantic.cardBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: presets.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:
                  MediaQuery.textScalerOf(context).scale(14) >= 21 ? 3 : 4,
              mainAxisSpacing: 10,
              crossAxisSpacing: 8,
              mainAxisExtent:
                  58 + MediaQuery.textScalerOf(context).scale(14) * 1.6,
            ),
            itemBuilder: (context, index) {
              final preset = presets[index];
              return _CategoryGridTile(
                preset: preset,
                onTap: () => onSelect(preset),
              );
            },
          ),
        ],
      ),
      ),
    );
  }
}

class _CategoryGridTile extends StatelessWidget {
  const _CategoryGridTile({
    required this.preset,
    required this.onTap,
  });

  final AccountIconPreset preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: Key('picker_preset_${preset.iconKey}'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AccountIcon(
              iconKey: preset.iconKey,
              fallbackName: preset.label,
              accentColor: preset.defaultAccentColor,
              size: 40,
            ),
            const SizedBox(height: 6),
            Text(
              preset.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BankSubPickerSheet extends StatefulWidget {
  const _BankSubPickerSheet({required this.forCreditCard});

  final bool forCreditCard;

  @override
  State<_BankSubPickerSheet> createState() => _BankSubPickerSheetState();
}

class _BankSubPickerSheetState extends State<_BankSubPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final allBanks = AccountIconRegistry.bankPresets;
    final filtered = _query.trim().isEmpty
        ? allBanks
        : allBanks
            .where((b) => b.label.contains(_query.trim()))
            .toList(growable: false);

    final genericKey = widget.forCreditCard ? 'credit_card' : 'bank_card';
    final genericPreset = AccountIconRegistry.findByKey(genericKey)!;
    final targetCategory =
        widget.forCreditCard ? AssetCategory.liability : AssetCategory.liquid;

    return Material(
      color: semantic.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            16 +
                MediaQuery.paddingOf(context).bottom +
                MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.forCreditCard ? '选择发卡银行（信用卡）' : '选择开户银行（储蓄卡）',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('取消'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('bank_search_field'),
            controller: _searchController,
            decoration: InputDecoration(
              hintText: '搜索银行名称，如：招商、工商',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 10),
          ListTile(
            key: Key('generic_${genericPreset.iconKey}_option'),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: AccountIcon(
              iconKey: genericPreset.iconKey,
              fallbackName: genericPreset.label,
              accentColor: genericPreset.defaultAccentColor,
              size: 36,
            ),
            title: Text(widget.forCreditCard ? '通用信用卡' : '通用银行卡'),
            subtitle: const Text('不限特定银行，使用通用卡片图标'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).pop(
              PickedAccountTemplate(
                preset: genericPreset,
                category: targetCategory,
                suggestedName: widget.forCreditCard ? '信用卡' : '银行卡',
              ),
            ),
          ),
          Divider(height: 12, color: semantic.cardBorder),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: filtered.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: semantic.cardBorder),
              itemBuilder: (context, index) {
                final bank = filtered[index];
                final suggested =
                    widget.forCreditCard ? '${bank.label}信用卡' : bank.label;
                return ListTile(
                  key: Key('bank_option_${bank.iconKey}'),
                  leading: AccountIcon(
                    iconKey: bank.iconKey,
                    fallbackName: bank.label,
                    accentColor: bank.defaultAccentColor,
                    size: 34,
                  ),
                  title: Text(suggested),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => Navigator.of(context).pop(
                    PickedAccountTemplate(
                      preset: bank,
                      category: targetCategory,
                      suggestedName: suggested,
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
