import 'dart:isolate';

import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/data/repositories/backup_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/services/tabular_import_service.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/external_import_guide_screen.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Wizard screen for importing `.csv` / `.xlsx` balance snapshots or
/// WeChat / Alipay / Qianji bills via Mode B anchor back-calculation.
class ImportWizardScreen extends ConsumerStatefulWidget {
  const ImportWizardScreen({super.key});

  @override
  ConsumerState<ImportWizardScreen> createState() => _ImportWizardScreenState();
}

class _ImportWizardScreenState extends ConsumerState<ImportWizardScreen> {
  static const TabularImportService _service = TabularImportService();

  bool _loading = false;
  bool _committing = false;
  String? _fileName;
  String? _errorMessage;
  ParsedImportFile? _parsedFile;
  ImportConflictPolicy _conflictPolicy =
      ImportConflictPolicy.fillEmptyDatesOnly;
  List<_AccountMappingDraft> _drafts = <_AccountMappingDraft>[];

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _disposeDrafts() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    _drafts = <_AccountMappingDraft>[];
  }

  Future<void> _pickAndParseFile() async {
    if (_loading || _committing) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final picked = await ref.read(backupPortProvider).pickFile(
            dialogTitle: '选择 CSV 或 Excel (.xlsx) 账单文件',
          );
      if (picked == null || !mounted) return;

      final todayKey = ref.read(todayKeyProvider);
      final fileName = picked.fileName;
      final bytes = picked.bytes;
      final parsed = bytes.length > 256 * 1024
          ? await Isolate.run(
              () => const TabularImportService().parseFile(
                fileName: fileName,
                bytes: bytes,
                todayKey: todayKey,
              ),
            )
          : _service.parseFile(
              fileName: fileName,
              bytes: bytes,
              todayKey: todayKey,
            );

      final existingAccounts =
          ref.read(activeAccountsWithBalancesProvider).value ??
              const <AccountWithBalance>[];
      final existingByLowerName = <String, AccountWithBalance>{
        for (final item in existingAccounts)
          item.account.name.trim().toLowerCase(): item,
      };

      final hasNamedAccounts =
          parsed.accounts.any((a) => !a.isUnassignedAccount);
      final nextDrafts = <_AccountMappingDraft>[];
      for (final account in parsed.accounts) {
        final matched =
            existingByLowerName[account.sourceName.trim().toLowerCase()];
        final initialCents = matched?.balanceCents ?? 0;
        final initialAnchorText = initialCents.remainder(100) == 0
            ? '${initialCents ~/ 100}'
            : MoneyParser.formatCents(initialCents, showSymbol: false)
                .replaceAll(',', '');

        nextDrafts.add(
          _AccountMappingDraft(
            source: account,
            included: !(account.isUnassignedAccount && hasNamedAccounts),
            targetAccountId: matched?.account.id,
            category: matched?.category ?? account.suggestedCategory,
            anchorController: TextEditingController(text: initialAnchorText),
          ),
        );
      }

      if (!mounted) {
        for (final d in nextDrafts) {
          d.dispose();
        }
        return;
      }

      _disposeDrafts();
      setState(() {
        _fileName = picked.fileName;
        _parsedFile = parsed;
        _drafts = nextDrafts;
      });
    } on TabularImportException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _errorMessage = '解析失败：$error');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _commitImport() async {
    final parsed = _parsedFile;
    if (parsed == null || _committing) return;

    final todayKey = ref.read(todayKeyProvider);
    final selectedDrafts = _drafts.where((d) => d.included).toList();
    if (selectedDrafts.isEmpty) {
      _showSnackBar('请至少勾选一个要导入的账户');
      return;
    }

    final plans = <AccountImportPlan>[];
    for (final draft in selectedDrafts) {
      final List<ImportedDaySnapshot> snapshots;
      if (draft.source.isModeB) {
        final rawAnchor = draft.anchorController.text.trim();
        final anchorCents = rawAnchor.isEmpty
            ? 0
            : MoneyParser.tryParseToCents(rawAnchor);
        if (anchorCents == null) {
          _showSnackBar('「${draft.source.sourceName}」的基准日余额格式无效');
          return;
        }
        final result = _service.buildSnapshotsForModeB(
          account: draft.source,
          anchorDateKey: todayKey,
          anchorBalanceCents: anchorCents,
          isLiability: draft.category == AssetCategory.liability,
        );
        snapshots = result.snapshots;
      } else {
        snapshots = draft.source.homogeneousSnapshots;
      }

      plans.add(
        AccountImportPlan(
          existingAccountId: draft.targetAccountId,
          newAccountName: draft.source.sourceName,
          category: draft.category,
          iconKey: draft.source.suggestedIconKey,
          accentColor: draft.source.suggestedAccentColor,
          snapshots: snapshots,
        ),
      );
    }

    setState(() => _committing = true);
    try {
      final result =
          await ref.read(backupRepositoryProvider).importAccountSnapshots(
                plans: plans,
                conflictPolicy: _conflictPolicy,
                sourceLabel: parsed.format.shortNote,
                todayKey: todayKey,
              );
      ref.invalidate(todayKeyProvider);
      if (mounted) {
        final msg = '导入完成：新建 ${result.createdAccounts} 个账户，写入 '
            '${result.writtenSnapshots} 条每日快照'
            '${result.skippedConflictSnapshots > 0 ? '，跳过 ${result.skippedConflictSnapshots} 条已存在日期' : ''}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              96 + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        );
        Navigator.of(context).pop(result);
      }
    } on Object catch (error) {
      _showSnackBar('写入失败：$error');
    } finally {
      if (mounted) {
        setState(() => _committing = false);
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final existingAccounts =
        ref.watch(activeAccountsWithBalancesProvider).value ??
            const <AccountWithBalance>[];
    final todayKey = ref.watch(todayKeyProvider);
    final masked = ref.watch(amountMaskedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('导入表格 / 外部账单'),
        actions: [
          IconButton(
            key: const Key('import_guide_icon_button'),
            tooltip: '外部软件适配说明',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ExternalImportGuideScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        key: const Key('import_wizard_list'),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          36 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _FilePickerHeroCard(
            semantic: semantic,
            theme: theme,
            loading: _loading,
            fileName: _fileName,
            onPickFile: _pickAndParseFile,
            onOpenGuide: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ExternalImportGuideScreen(),
                ),
              );
            },
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: semantic.negative.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: semantic.negative.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                _errorMessage!,
                style: TextStyle(color: semantic.negative),
              ),
            ),
          ],
          if (_parsedFile != null) ...[
            const SizedBox(height: 16),
            _ParsedSummaryCard(
              parsed: _parsedFile!,
              semantic: semantic,
              theme: theme,
            ),
            if (_drafts.any((d) => d.included && d.source.isModeB)) ...[
              const SizedBox(height: 12),
              _ModeBCaveatBanner(semantic: semantic, theme: theme),
            ],
            const SizedBox(height: 16),
            Text(
              '同日快照冲突策略',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<ImportConflictPolicy>(
              key: const Key('import_conflict_policy_selector'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<ImportConflictPolicy>(
                  value: ImportConflictPolicy.fillEmptyDatesOnly,
                  label: Text('仅补齐空白日期'),
                ),
                ButtonSegment<ImportConflictPolicy>(
                  value: ImportConflictPolicy.overwriteExistingDates,
                  label: Text('覆盖同日快照'),
                ),
              ],
              selected: <ImportConflictPolicy>{_conflictPolicy},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) {
                  setState(() => _conflictPolicy = sel.first);
                }
              },
            ),
            const SizedBox(height: 16),
            Text(
              '账户映射与预览 (${_drafts.where((d) => d.included).length}/${_drafts.length})',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _drafts.length; i++) ...[
              _AccountMappingCard(
                draft: _drafts[i],
                todayKey: todayKey,
                masked: masked,
                service: _service,
                existingAccounts: existingAccounts,
                semantic: semantic,
                theme: theme,
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('confirm_tabular_import_button'),
              onPressed: _committing ? null : _commitImport,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _committing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('确认导入每日快照'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountMappingDraft {
  _AccountMappingDraft({
    required this.source,
    required this.included,
    required this.targetAccountId,
    required this.category,
    required this.anchorController,
  });

  final ParsedImportAccount source;
  bool included;
  String? targetAccountId;
  AssetCategory category;
  final TextEditingController anchorController;

  void dispose() => anchorController.dispose();
}

class _FilePickerHeroCard extends StatelessWidget {
  const _FilePickerHeroCard({
    required this.semantic,
    required this.theme,
    required this.loading,
    required this.fileName,
    required this.onPickFile,
    required this.onOpenGuide,
  });

  final SemanticColors semantic;
  final ThemeData theme;
  final bool loading;
  final String? fileName;
  final VoidCallback onPickFile;
  final VoidCallback onOpenGuide;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.upload_file_rounded,
                color: theme.colorScheme.primary,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName ?? '选择 .csv 或 .xlsx 文件',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '支持净界 CSV、自定义余额表、银行流水及微信/支付宝/钱迹账单',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('pick_tabular_file_button'),
            onPressed: loading ? null : onPickFile,
            icon: loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_open_rounded),
            label: Text(fileName == null ? '从手机文件选择' : '重新选择文件'),
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('open_import_guide_button'),
            onPressed: onOpenGuide,
            child: const Text('查看微信 / 支付宝 / 钱迹导出与单日分隔说明 →'),
          ),
        ],
      ),
    );
  }
}

class _ParsedSummaryCard extends StatelessWidget {
  const _ParsedSummaryCard({
    required this.parsed,
    required this.semantic,
    required this.theme,
  });

  final ParsedImportFile parsed;
  final SemanticColors semantic;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  parsed.format.displayName,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '编码: ${parsed.encoding}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '共解析 ${parsed.rawRecordCount} 条原始记录 → 按自然日分隔合并为 '
            '${parsed.accounts.length} 个账户 · ${parsed.totalMergedDayCount} 条每日节点'
            '${parsed.skippedNeutralCount > 0 ? '，已跳过 ${parsed.skippedNeutralCount} 条中性/不计收支记录' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _ModeBCaveatBanner extends StatelessWidget {
  const _ModeBCaveatBanner({
    required this.semantic,
    required this.theme,
  });

  final SemanticColors semantic;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final warningAmber = theme.brightness == Brightness.dark
        ? const Color(0xFFF59E0B)
        : const Color(0xFFD97706);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warningAmber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: warningAmber.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: warningAmber,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '当前为流水账单，按自然日归并后通过基准日余额倒推历史快照。微信与支付宝账单不含纯银行卡间流水，银行卡余额建议用银行对账单或手动微调。',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountMappingCard extends StatelessWidget {
  const _AccountMappingCard({
    required this.draft,
    required this.todayKey,
    required this.masked,
    required this.service,
    required this.existingAccounts,
    required this.semantic,
    required this.theme,
    required this.onChanged,
  });

  final _AccountMappingDraft draft;
  final String todayKey;
  final bool masked;
  final TabularImportService service;
  final List<AccountWithBalance> existingAccounts;
  final SemanticColors semantic;
  final ThemeData theme;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final isModeB = draft.source.isModeB;
    final warningAmber = theme.brightness == Brightness.dark
        ? const Color(0xFFF59E0B)
        : const Color(0xFFD97706);
    ModeBPreviewResult? modeBPreview;
    if (isModeB && draft.included) {
      final raw = draft.anchorController.text.trim();
      final cents = raw.isEmpty ? 0 : MoneyParser.tryParseToCents(raw);
      if (cents != null) {
        modeBPreview = service.buildSnapshotsForModeB(
          account: draft.source,
          anchorDateKey: todayKey,
          anchorBalanceCents: cents,
          isLiability: draft.category == AssetCategory.liability,
        );
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: draft.included,
                onChanged: (v) {
                  draft.included = v ?? false;
                  onChanged();
                },
              ),
              AccountIcon(
                iconKey: draft.source.suggestedIconKey,
                fallbackName: draft.source.sourceName,
                accentColor: draft.source.suggestedAccentColor,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.source.sourceName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${draft.source.earliestDateKey ?? '-'} ~ '
                      '${draft.source.latestDateKey ?? '-'} · '
                      '${draft.source.mergedDayCount} 个自然日'
                      '${isModeB ? '' : ' · 精确余额'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (draft.source.isUnassignedAccount && !draft.included) ...[
            const SizedBox(height: 6),
            Text(
              '原账单未填账户名，默认跳过；勾选后可按流水倒推导入',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (draft.included) ...[
            if (!isModeB && draft.source.homogeneousSnapshots.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                masked
                    ? '快照预览：${AmountText.maskedPlaceholder}'
                    : (draft.source.homogeneousSnapshots.length == 1
                        ? '快照预览：${draft.source.homogeneousSnapshots.first.dateKey} '
                            '余额 ${MoneyParser.formatCents(draft.source.homogeneousSnapshots.first.balanceCents)}'
                        : '快照预览：首日 '
                            '${MoneyParser.formatCents(draft.source.homogeneousSnapshots.first.balanceCents)}'
                            ' → 最新 '
                            '${MoneyParser.formatCents(draft.source.homogeneousSnapshots.last.balanceCents)}'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: existingAccounts.any(
                (a) => a.account.id == draft.targetAccountId,
              )
                  ? draft.targetAccountId
                  : null,
              decoration: InputDecoration(
                labelText: '导入到目标账户',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    '新建账户：${draft.source.sourceName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final existing in existingAccounts)
                  DropdownMenuItem<String?>(
                    value: existing.account.id,
                    child: Text(
                      '合并到：${existing.account.name} (${existing.category.displayName})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                draft.targetAccountId = value;
                if (value != null) {
                  final match = existingAccounts.firstWhere(
                    (a) => a.account.id == value,
                  );
                  draft.category = match.category;
                  if (isModeB) {
                    draft.anchorController.text = MoneyParser.formatCents(
                      match.balanceCents,
                      showSymbol: false,
                    ).replaceAll(',', '');
                  }
                }
                onChanged();
              },
            ),
            if (draft.targetAccountId == null) ...[
              const SizedBox(height: 10),
              SegmentedButton<AssetCategory>(
                showSelectedIcon: false,
                segments: [
                  for (final cat in AssetCategory.values)
                    ButtonSegment<AssetCategory>(
                      value: cat,
                      label: Text(cat.displayName),
                    ),
                ],
                selected: <AssetCategory>{draft.category},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) {
                    draft.category = sel.first;
                    onChanged();
                  }
                },
              ),
            ],
            if (isModeB) ...[
              const SizedBox(height: 10),
              TextField(
                controller: draft.anchorController,
                obscureText: masked,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: '当前基准日 ($todayKey) 真实余额 (¥)',
                  prefixText: '¥ ',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (_) => onChanged(),
              ),
              if (modeBPreview != null) ...[
                const SizedBox(height: 6),
                Text(
                  masked
                      ? '倒推预览：${AmountText.maskedPlaceholder}，生成 ${modeBPreview.snapshots.length} 个日终节点'
                      : '倒推预览：首日 ${MoneyParser.formatCents(modeBPreview.earliestBalanceCents ?? 0)} '
                          '→ 基准日 ${MoneyParser.formatCents(modeBPreview.latestBalanceCents ?? 0)}'
                          '，生成 ${modeBPreview.snapshots.length} 个日终节点',
                  style: theme.textTheme.bodySmall,
                ),
                if (modeBPreview.clampedNegativeDaysCount > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    '⚠️ 有 ${modeBPreview.clampedNegativeDaysCount} 天倒推低于 0 已自动归零，通常因缺少早期充值或跨卡转入记录',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: warningAmber,
                    ),
                  ),
                ],
              ],
            ],
          ],
        ],
      ),
    );
  }
}
