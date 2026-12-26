import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/valuation_engine.dart';
import 'package:clear_asset/features/assets/account_form_screen.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Frosted modal bottom sheet for updating a single account's natural-day balance
/// and inspecting its recent edit logs.
class BalanceEditSheet extends ConsumerStatefulWidget {
  const BalanceEditSheet({
    super.key,
    required this.account,
    required this.currentBalanceCents,
  });

  final AccountRow account;
  final int currentBalanceCents;

  static Future<void> show(
    BuildContext context, {
    required AccountRow account,
    required int currentBalanceCents,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BalanceEditSheet(
        account: account,
        currentBalanceCents: currentBalanceCents,
      ),
    );
  }

  @override
  ConsumerState<BalanceEditSheet> createState() => _BalanceEditSheetState();
}

class _BalanceEditSheetState extends ConsumerState<BalanceEditSheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late final TextEditingController _exclusionAmountController;
  late final FocusNode _amountFocusNode;
  late String _selectedDateKey;
  bool _userEditedAmount = false;
  bool _didInitialSelectAll = false;
  bool _recordExclusion = false;
  bool _userEditedExclusionAmount = false;
  AdjustmentType _exclusionType = AdjustmentType.salary;
  String? _amountError;
  String? _exclusionError;
  bool _saving = false;
  bool _mutatingLog = false;
  DeletedEditLogResult? _lastDeletedLog;

  @override
  void initState() {
    super.initState();
    _amountFocusNode = FocusNode();
    final initialText = widget.currentBalanceCents > 0
        ? _formatEditableInput(widget.currentBalanceCents)
        : '';
    _amountController = TextEditingController(text: initialText);
    _selectAllAmount();
    _amountFocusNode.addListener(_handleAmountFocusChange);
    _noteController = TextEditingController();
    _exclusionAmountController = TextEditingController();
    _selectedDateKey = ref.read(todayKeyProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_amountFocusNode.hasFocus) {
        _amountFocusNode.requestFocus();
      }
      _selectAllAmountIfNeeded();
    });
  }

  @override
  void dispose() {
    _amountFocusNode.removeListener(_handleAmountFocusChange);
    _amountFocusNode.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _exclusionAmountController.dispose();
    super.dispose();
  }

  void _selectAllAmount() {
    final text = _amountController.text;
    _amountController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.length,
    );
  }

  void _selectAllAmountIfNeeded() {
    if (_didInitialSelectAll || _userEditedAmount) return;
    _didInitialSelectAll = true;
    if (_amountController.text.isEmpty) return;
    _selectAllAmount();
  }

  void _handleAmountFocusChange() {
    if (_amountFocusNode.hasFocus &&
        !_didInitialSelectAll &&
        !_userEditedAmount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_amountFocusNode.hasFocus) {
          _selectAllAmountIfNeeded();
        }
      });
    }
  }

  static String _formatEditableInput(int cents) {
    final yuan = cents ~/ 100;
    final fen = cents.remainder(100).abs().toString().padLeft(2, '0');
    return '$yuan.$fen';
  }

  Future<void> _pickDate(String todayKey) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateKey.parse(_selectedDateKey),
      firstDate: DateTime(2000, 1, 1),
      lastDate: DateKey.parse(todayKey),
    );
    if (picked == null || !mounted) return;

    final nextDateKey = DateKey.format(picked);
    final snapshots = ref.read(allSnapshotsProvider).value;
    final carriedCents = snapshots != null
        ? const ValuationEngine().effectiveBalanceOn(
            widget.account.id,
            nextDateKey,
            snapshots,
          )
        : await ref
            .read(snapshotRepositoryProvider)
            .getEffectiveBalanceOn(widget.account.id, nextDateKey);
    if (!mounted) return;

    if (!_userEditedAmount) {
      final nextText =
          carriedCents > 0 ? _formatEditableInput(carriedCents) : '';
      _amountController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: nextText.length,
        ),
      );
    }

    final nextParsed = MoneyParser.tryParseToCents(_amountController.text);
    final nextDelta = nextParsed == null ? 0 : nextParsed - carriedCents;

    setState(() {
      _selectedDateKey = nextDateKey;
      if (nextDelta == 0) {
        _recordExclusion = false;
        _exclusionError = null;
        _userEditedExclusionAmount = false;
      } else if (_recordExclusion) {
        _syncExclusionDefaultsForDelta(nextDelta);
      }
    });
  }

  Future<int> _resolveBaselineCentsForSave(
    AccountRow account,
    int liveBalanceCents,
    String todayKey,
  ) async {
    final snapshots = ref.read(allSnapshotsProvider).value;
    if (snapshots != null) {
      return const ValuationEngine().effectiveBalanceOn(
        account.id,
        _selectedDateKey,
        snapshots,
      );
    }
    if (_selectedDateKey == todayKey) {
      return liveBalanceCents;
    }
    return ref
        .read(snapshotRepositoryProvider)
        .getEffectiveBalanceOn(account.id, _selectedDateKey);
  }

  void _syncExclusionDefaultsForDelta(int deltaCents) {
    if (_userEditedExclusionAmount) return;
    _exclusionAmountController.text =
        deltaCents != 0 ? _formatEditableInput(deltaCents.abs()) : '';
    _exclusionType = deltaCents >= 0
        ? AdjustmentType.salary
        : AdjustmentType.toInvestment;
  }

  Future<void> _saveBalance(
    AccountRow account,
    int liveBalanceCents,
    String todayKey,
  ) async {
    if (_saving || _mutatingLog) return;
    final parsedCents = MoneyParser.tryParseToCents(_amountController.text);
    if (parsedCents == null) {
      setState(() {
        _amountError = '请输入有效金额（非负且最多两位小数）';
      });
      return;
    }

    final category = AssetCategory.fromStorage(account.category);
    final baselineCents =
        await _resolveBaselineCentsForSave(account, liveBalanceCents, todayKey);
    if (!mounted) return;
    final deltaCents = parsedCents - baselineCents;
    final shouldRecordExclusion = _recordExclusion &&
        category == AssetCategory.liquid &&
        account.includeInTotal &&
        deltaCents != 0;

    int? exclusionCents;
    if (shouldRecordExclusion) {
      exclusionCents =
          MoneyParser.tryParseToCents(_exclusionAmountController.text);
      if (exclusionCents == null || exclusionCents <= 0) {
        setState(() {
          _exclusionError = '请输入大于 0 的排除金额';
        });
        return;
      }
    }

    setState(() {
      _amountError = null;
      _exclusionError = null;
      _saving = true;
    });

    final trimmedNote = _noteController.text.trim();
    final effectiveNow = effectiveNowForDateKey(todayKey);
    try {
      await ref.read(snapshotRepositoryProvider).upsertDailyBalance(
            accountId: account.id,
            recordDate: _selectedDateKey,
            balanceCents: parsedCents,
            note: trimmedNote.isEmpty ? null : trimmedNote,
            exclusion: shouldRecordExclusion && exclusionCents != null
                ? BalanceExclusionInput(
                    type: _exclusionType,
                    amountCents: exclusionCents,
                    label: trimmedNote.isEmpty ? account.name : trimmedNote,
                  )
                : null,
            now: effectiveNow,
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _openEditAccount(
    AccountRow account,
    int liveBalanceCents,
  ) async {
    final result = await Navigator.of(context).push<AccountFormResult>(
      MaterialPageRoute<AccountFormResult>(
        builder: (_) => AccountFormScreen(
          existingAccount: account,
          currentBalanceCents: liveBalanceCents,
        ),
      ),
    );
    if (!mounted) return;
    if (result == AccountFormResult.archived ||
        result == AccountFormResult.deleted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmAndDeleteLog(
    BalanceEditLogRow log, {
    required bool masked,
  }) async {
    if (_mutatingLog || _saving) return;

    final repo = ref.read(snapshotRepositoryProvider);
    final DeleteEditLogPreview preview;
    try {
      preview = await repo.previewDeleteEditLog(log.id);
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('读取记录失败：$error')),
        );
      }
      return;
    }
    if (!mounted) return;
    if (!preview.isLatestForDate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('同一天存在较新的修改，请先撤销该日较新的记录')),
      );
      return;
    }

    final isOnlyLogForDate = preview.isOnlyLogForDate;
    final fallbackBalanceCents = preview.fallbackBalanceCents;
    final sameDayAdjustments = preview.sameDayAdjustments;
    final formattedFallback = masked
        ? AmountText.maskedPlaceholder
        : MoneyParser.formatCents(fallbackBalanceCents);
    final totalAdjCents = sameDayAdjustments.fold<int>(
      0,
      (sum, row) => sum + row.amountCents,
    );
    final formattedAdjTotal = masked
        ? AmountText.maskedPlaceholder
        : MoneyParser.formatCents(totalAdjCents);
    var deleteAdjustmentsToo = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final dialogTheme = Theme.of(dialogContext);
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(isOnlyLogForDate ? '删除该日快照？' : '撤销此次修改？'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOnlyLogForDate
                      ? '将删除 ${log.recordDate} 的快照记录，该日将沿用上一期余额 $formattedFallback。'
                      : '将撤销 ${log.recordDate} 的最近一次修改，当日快照将回滚至 $formattedFallback。',
                ),
                if (sameDayAdjustments.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '提示：${log.recordDate} 存在 ${sameDayAdjustments.length} 条非消费排除记录（合计 $formattedAdjTotal），删除余额记录不会自动清除它们。',
                    style: dialogTheme.textTheme.bodySmall?.copyWith(
                      color: dialogTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    key: const Key('delete_same_day_adjustments_checkbox'),
                    value: deleteAdjustmentsToo,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    title: Text(
                      '同时删除该日 ${sameDayAdjustments.length} 条排除记录',
                      style: dialogTheme.textTheme.bodySmall,
                    ),
                    onChanged: (v) => setDialogState(
                      () => deleteAdjustmentsToo = v ?? false,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                key: const Key('confirm_delete_edit_log_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: dialogTheme.colorScheme.error,
                  foregroundColor: dialogTheme.colorScheme.onError,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(isOnlyLogForDate ? '确认删除' : '确认撤销'),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _mutatingLog = true);
    try {
      final result = await repo.deleteOrUndoEditLog(
        log.id,
        deleteSameDayAdjustments: deleteAdjustmentsToo,
      );
      final shouldRefreshInput =
          !_userEditedAmount && log.recordDate.compareTo(_selectedDateKey) <= 0;
      final refreshedCents = shouldRefreshInput
          ? await repo.getEffectiveBalanceOn(
              widget.account.id,
              _selectedDateKey,
            )
          : null;
      if (!mounted) return;
      setState(() {
        _lastDeletedLog = result;
        if (shouldRefreshInput && refreshedCents != null) {
          final nextText =
              refreshedCents > 0 ? _formatEditableInput(refreshedCents) : '';
          _amountController.value = TextEditingValue(
            text: nextText,
            selection: TextSelection(
              baseOffset: 0,
              extentOffset: nextText.length,
            ),
          );
        }
      });
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('操作失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutatingLog = false);
      }
    }
  }

  Future<void> _undoLastDelete() async {
    final deleted = _lastDeletedLog;
    if (deleted == null || _mutatingLog) return;
    final repo = ref.read(snapshotRepositoryProvider);
    setState(() => _mutatingLog = true);
    try {
      await repo.restoreDeletedEditLog(deleted);
      final shouldRefreshInput = !_userEditedAmount &&
          deleted.deletedLog.recordDate.compareTo(_selectedDateKey) <= 0;
      final refreshedCents = shouldRefreshInput
          ? await repo.getEffectiveBalanceOn(
              widget.account.id,
              _selectedDateKey,
            )
          : null;
      if (!mounted) return;
      setState(() {
        _lastDeletedLog = null;
        if (shouldRefreshInput && refreshedCents != null) {
          final nextText =
              refreshedCents > 0 ? _formatEditableInput(refreshedCents) : '';
          _amountController.value = TextEditingValue(
            text: nextText,
            selection: TextSelection(
              baseOffset: 0,
              extentOffset: nextText.length,
            ),
          );
        }
      });
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('撤销失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutatingLog = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final todayKey = ref.watch(todayKeyProvider);
    final masked = ref.watch(amountMaskedProvider);
    final logsAsync = ref.watch(accountEditLogsProvider(widget.account.id));
    final activeItems = ref.watch(activeAccountsWithBalancesProvider).value;

    var liveAccount = widget.account;
    var liveBalanceCents = widget.currentBalanceCents;
    if (activeItems != null) {
      for (final item in activeItems) {
        if (item.account.id == widget.account.id) {
          liveAccount = item.account;
          liveBalanceCents = item.balanceCents;
          break;
        }
      }
    }

    final category = AssetCategory.fromStorage(liveAccount.category);
    final categoryColor = semantic.forCategory(category);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final dateLabel =
        _selectedDateKey == todayKey ? '今天' : _selectedDateKey;
    final snapshots = ref.watch(allSnapshotsProvider).value;
    final hasKnownBaseline = snapshots != null || _selectedDateKey == todayKey;
    final baselineCents = snapshots != null
        ? const ValuationEngine().effectiveBalanceOn(
            liveAccount.id,
            _selectedDateKey,
            snapshots,
          )
        : (_selectedDateKey == todayKey ? liveBalanceCents : 0);
    final parsedInputCents = MoneyParser.tryParseToCents(_amountController.text);
    final inputDeltaCents =
        parsedInputCents == null ? 0 : parsedInputCents - baselineCents;
    final showExclusionShortcut = hasKnownBaseline &&
        category == AssetCategory.liquid &&
        liveAccount.includeInTotal &&
        inputDeltaCents != 0;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: FrostedContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + safeBottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurfaceVariant
                          .withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    AccountIcon(
                      iconKey: liveAccount.iconKey,
                      fallbackName: liveAccount.name,
                      accentColor: liveAccount.accentColor,
                      size: 38,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            liveAccount.name,
                            style: theme.textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            masked
                                ? '${category.displayName} · 当前 ${AmountText.maskedPlaceholder}'
                                : '${category.displayName} · 当前 ${MoneyParser.formatCents(liveBalanceCents)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: categoryColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      key: const Key('edit_account_button'),
                      onPressed: () =>
                          _openEditAccount(liveAccount, liveBalanceCents),
                      child: const Text('编辑账户'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('balance_amount_field'),
                  controller: _amountController,
                  focusNode: _amountFocusNode,
                  autofocus: true,
                  obscureText: masked,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    labelText: '账户余额 (¥)',
                    hintText: '0.00',
                    prefixText: '¥ ',
                    errorText: _amountError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (_) {
                    _userEditedAmount = true;
                    final nextParsed =
                        MoneyParser.tryParseToCents(_amountController.text);
                    final nextDelta =
                        nextParsed == null ? 0 : nextParsed - baselineCents;
                    setState(() {
                      if (_amountError != null) _amountError = null;
                      if (nextDelta == 0) {
                        _recordExclusion = false;
                        _exclusionError = null;
                        _userEditedExclusionAmount = false;
                      } else if (_recordExclusion) {
                        _syncExclusionDefaultsForDelta(nextDelta);
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ActionChip(
                      key: const Key('balance_date_chip'),
                      avatar: const Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                      ),
                      label: Text(dateLabel),
                      onPressed: () => _pickDate(todayKey),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const Key('balance_note_field'),
                        controller: _noteController,
                        maxLines: 1,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: '备注（可选）',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (showExclusionShortcut) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '同时登记为非消费排除',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            Switch.adaptive(
                              key: const Key('balance_exclusion_toggle'),
                              value: _recordExclusion,
                              onChanged: (v) {
                                setState(() {
                                  _recordExclusion = v;
                                  _exclusionError = null;
                                  if (v) {
                                    _userEditedExclusionAmount = false;
                                    _syncExclusionDefaultsForDelta(
                                      inputDeltaCents,
                                    );
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                        if (_recordExclusion) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final item in AdjustmentType.values)
                                ChoiceChip(
                                  key: Key(
                                    'balance_exclusion_type_${item.storageValue}',
                                  ),
                                  label: Text(item.displayName),
                                  selected: item == _exclusionType,
                                  onSelected: (_) =>
                                      setState(() => _exclusionType = item),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('balance_exclusion_amount_field'),
                            controller: _exclusionAmountController,
                            obscureText: masked,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: '排除金额 (¥)',
                              helperText: '默认取本次变动差额，如发薪当日有消费可改为实际到账额',
                              helperMaxLines: 2,
                              prefixText: '¥ ',
                              isDense: true,
                              errorText: _exclusionError,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onChanged: (_) {
                              _userEditedExclusionAmount = true;
                              if (_exclusionError != null) {
                                setState(() => _exclusionError = null);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('balance_save_button'),
                  onPressed: (_saving || _mutatingLog)
                      ? null
                      : () => _saveBalance(
                            liveAccount,
                            liveBalanceCents,
                            todayKey,
                          ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('保存'),
                ),
                const SizedBox(height: 18),
                Text(
                  '最近变动记录',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_lastDeletedLog != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('deleted_log_undo_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _lastDeletedLog!.deletedWholeDaySnapshot
                                ? '已删除 ${_lastDeletedLog!.deletedLog.recordDate} 快照'
                                : '已撤销 ${_lastDeletedLog!.deletedLog.recordDate} 最近修改',
                            style: theme.textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          key: const Key('undo_deleted_log_button'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _mutatingLog ? null : _undoLastDelete,
                          child: const Text('撤销'),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 28,
                            height: 28,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 16),
                          tooltip: '关闭提示',
                          onPressed: () =>
                              setState(() => _lastDeletedLog = null),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                logsAsync.when(
                  data: (logs) {
                    if (logs.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '暂无变动记录',
                          style: theme.textTheme.bodySmall,
                        ),
                      );
                    }
                    final latestLogIdByDate = <String, String>{};
                    final logsByDate = <String, List<BalanceEditLogRow>>{};
                    for (final log in logs) {
                      latestLogIdByDate.putIfAbsent(
                        log.recordDate,
                        () => log.id,
                      );
                      logsByDate
                          .putIfAbsent(
                            log.recordDate,
                            () => <BalanceEditLogRow>[],
                          )
                          .add(log);
                    }
                    final visibleLogs = logs.take(8).toList();
                    return Column(
                      children: [
                        for (final log in visibleLogs)
                          Builder(
                            builder: (_) {
                              final sameDay = logsByDate[log.recordDate]!;
                              final isLatestForDate =
                                  latestLogIdByDate[log.recordDate] == log.id;
                              final isOnlyLogForDate = sameDay.length == 1;
                              return _EditLogRow(
                                log: log,
                                semantic: semantic,
                                masked: masked,
                                canDelete: isLatestForDate && !_mutatingLog,
                                isOlderSameDay: !isLatestForDate,
                                isOnlyLogForDate: isOnlyLogForDate,
                                onDelete: isLatestForDate
                                    ? () => _confirmAndDeleteLog(
                                          log,
                                          masked: masked,
                                        )
                                    : null,
                              );
                            },
                          ),
                      ],
                    );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                  error: (err, _) => Text(
                    '记录加载失败: $err',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditLogRow extends StatelessWidget {
  const _EditLogRow({
    required this.log,
    required this.semantic,
    required this.masked,
    required this.canDelete,
    required this.isOlderSameDay,
    required this.isOnlyLogForDate,
    this.onDelete,
  });

  final BalanceEditLogRow log;
  final SemanticColors semantic;
  final bool masked;
  final bool canDelete;
  final bool isOlderSameDay;
  final bool isOnlyLogForDate;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final diff = log.newCents - log.previousCents;
    final diffColor = diff > 0
        ? semantic.positive
        : (diff < 0 ? semantic.negative : theme.colorScheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              log.recordDate,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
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
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (log.note != null && log.note!.trim().isNotEmpty)
                  Text(
                    log.note!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            masked
                ? AmountText.maskedPlaceholder
                : MoneyParser.formatCents(diff, showPlusSign: true),
            style: theme.textTheme.bodySmall?.copyWith(
              color: diffColor,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 2),
          IconButton(
            key: Key('delete_edit_log_${log.id}'),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            iconSize: 18,
            tooltip: isOlderSameDay
                ? '请先撤销同日较新的记录'
                : (isOnlyLogForDate ? '删除该日快照' : '撤销此次修改'),
            icon: Icon(
              isOnlyLogForDate
                  ? Icons.delete_outline_rounded
                  : Icons.undo_rounded,
              color: theme.colorScheme.onSurfaceVariant.withValues(
                alpha: canDelete ? 0.8 : 0.25,
              ),
            ),
            onPressed: canDelete ? onDelete : null,
          ),
        ],
      ),
    );
  }
}
