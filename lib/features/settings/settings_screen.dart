import 'dart:convert';
import 'dart:typed_data';

import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/repositories/backup_repository.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/archived_accounts_screen.dart';
import 'package:clear_asset/features/settings/external_import_guide_screen.dart';
import 'package:clear_asset/features/settings/import_wizard_screen.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings & Preferences center (`我的` tab).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const String _appVersion = '1.4.0';
  bool _busyBackup = false;

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            92 + MediaQuery.paddingOf(context).bottom,
          ),
        ),
      );
  }

  Future<void> _updatePrefs(AppPreferences next) async {
    try {
      await ref.read(settingsRepositoryProvider).updatePreferences(next);
    } on Object catch (error) {
      _showSnackBar('保存设置失败：$error');
    }
  }

  Future<void> _toggleBiometricLock(AppPreferences prefs, bool enabled) async {
    if (enabled) {
      final auth = ref.read(biometricAuthenticatorProvider);
      final supported = await auth.isSupported();
      if (!supported) {
        _showSnackBar('当前设备不支持或未设置生物识别/锁屏密码');
        return;
      }
      final verified = await auth.authenticate(
        reason: '验证身份以启用生物识别解锁',
      );
      if (!verified) {
        _showSnackBar('身份验证未通过，未开启生物识别解锁');
        return;
      }
    }
    await _updatePrefs(prefs.copyWith(biometricLockEnabled: enabled));
  }

  Future<void> _exportPayload({
    required String sheetTitle,
    required String fileName,
    required String content,
    required String mimeType,
    required String subject,
    bool allowCopy = false,
  }) async {
    if (_busyBackup) return;
    final destination = await showModalBottomSheet<_ExportDestination>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExportActionSheet(
        title: sheetTitle,
        allowCopy: allowCopy,
      ),
    );
    if (destination == null || !mounted) return;

    if (destination == _ExportDestination.copyToClipboard) {
      try {
        await Clipboard.setData(ClipboardData(text: content));
        _showSnackBar('已复制到剪贴板，可直接粘贴给 AI');
      } on Object catch (error) {
        _showSnackBar('复制失败：$error');
      }
      return;
    }

    setState(() => _busyBackup = true);
    try {
      final bytes = Uint8List.fromList(utf8.encode(content));
      final port = ref.read(backupPortProvider);
      switch (destination) {
        case _ExportDestination.saveLocally:
          final saved = await port.saveFileLocally(
            fileName: fileName,
            bytes: bytes,
            mimeType: mimeType,
            dialogTitle: '选择保存位置',
          );
          if (saved) {
            _showSnackBar('已保存到本地文件：$fileName');
          }
        case _ExportDestination.share:
          await port.shareFile(
            fileName: fileName,
            bytes: bytes,
            mimeType: mimeType,
            subject: subject,
          );
          _showSnackBar('已调起系统分享');
        case _ExportDestination.copyToClipboard:
          break;
      }
    } on Object catch (error) {
      _showSnackBar('导出失败：$error');
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }
  }

  Future<void> _exportAiReport() async {
    if (_busyBackup) return;
    final format = await showModalBottomSheet<_AiExportFormat>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AiExportFormatSheet(),
    );
    if (format == null || !mounted) return;

    setState(() => _busyBackup = true);
    final String content;
    final String todayKey;
    try {
      todayKey = ref.read(todayKeyProvider);
      final repo = ref.read(backupRepositoryProvider);
      content = switch (format) {
        _AiExportFormat.markdown =>
          await repo.exportAiReportMarkdown(todayKey: todayKey),
        _AiExportFormat.json =>
          await repo.exportAiReportJson(todayKey: todayKey),
      };
    } on Object catch (error) {
      _showSnackBar('生成 AI 报告失败：$error');
      return;
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }
    if (!mounted) return;

    switch (format) {
      case _AiExportFormat.markdown:
        await _exportPayload(
          sheetTitle: '导出 AI 分析报告 (.md)',
          fileName: 'clearasset-ai-report-$todayKey.md',
          content: content,
          mimeType: 'text/markdown',
          subject: '净界 ClearAsset AI 分析报告',
          allowCopy: true,
        );
      case _AiExportFormat.json:
        await _exportPayload(
          sheetTitle: '导出 AI 语义 JSON (.json)',
          fileName: 'clearasset-ai-report-$todayKey.json',
          content: content,
          mimeType: 'application/json',
          subject: '净界 ClearAsset AI 语义数据',
          allowCopy: true,
        );
    }
  }

  Future<void> _exportJson() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    final String json;
    final String todayKey;
    try {
      todayKey = ref.read(todayKeyProvider);
      json = await ref.read(backupRepositoryProvider).exportJson();
    } on Object catch (error) {
      _showSnackBar('导出备份失败：$error');
      return;
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }
    if (!mounted) return;
    await _exportPayload(
      sheetTitle: '导出完整备份 (.json)',
      fileName: 'clearasset-backup-$todayKey.json',
      content: json,
      mimeType: 'application/json',
      subject: '净界 ClearAsset 完整备份',
    );
  }

  Future<void> _restoreJson() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);

    final String rawJson;
    final BackupSummary summary;
    try {
      final picked = await ref.read(backupPortProvider).pickFile(
            dialogTitle: '选择净界 ClearAsset 备份文件 (.json)',
          );
      if (picked == null || !mounted) return;
      final extLower = picked.fileName.toLowerCase();
      if (extLower.isNotEmpty &&
          extLower.contains('.') &&
          !extLower.endsWith('.json')) {
        _showSnackBar('请选择 .json 格式的净界完整备份文件');
        return;
      }
      var rawBytes = picked.bytes;
      if (rawBytes.length >= 3 &&
          rawBytes[0] == 0xEF &&
          rawBytes[1] == 0xBB &&
          rawBytes[2] == 0xBF) {
        rawBytes = rawBytes.sublist(3);
      }
      try {
        rawJson = utf8.decode(rawBytes);
      } on FormatException {
        _showSnackBar('所选文件编码无效，不是有效的净界 .json 备份文件');
        return;
      }
      summary = await ref.read(backupRepositoryProvider).validateJson(rawJson);
    } on BackupValidationException catch (e) {
      _showSnackBar('备份文件校验失败：${e.message}');
      return;
    } on Object catch (error) {
      _showSnackBar('恢复失败：$error');
      return;
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _RestoreConfirmationDialog(summary: summary),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyBackup = true);
    try {
      await ref.read(backupRepositoryProvider).restoreFromJson(
            rawJson,
            todayKey: ref.read(todayKeyProvider),
          );
      ref.invalidate(todayKeyProvider);
      ref.invalidate(selectedCycleKeyProvider);
      ref.invalidate(includeExcludedAccountsProvider);
      _showSnackBar('备份恢复成功（为防设备锁死，生物识别锁已重置为关闭）');
    } on BackupValidationException catch (e) {
      _showSnackBar('备份文件校验失败：${e.message}');
    } on Object catch (error) {
      _showSnackBar('恢复失败：$error');
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }
  }

  Future<void> _exportCsv() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    final String csv;
    final String todayKey;
    try {
      todayKey = ref.read(todayKeyProvider);
      csv = await ref
          .read(backupRepositoryProvider)
          .exportDailyCsv(todayKey: todayKey);
    } on Object catch (error) {
      _showSnackBar('导出表格失败：$error');
      return;
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }
    if (!mounted) return;
    await _exportPayload(
      sheetTitle: '导出每日资产表格 (.csv)',
      fileName: 'clearasset-daily-$todayKey.csv',
      content: csv,
      mimeType: 'text/csv',
      subject: '净界 ClearAsset 每日资产明细',
    );
  }

  Future<void> _openPaydaySettings(PaydayConfig config) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaydaySettingsSheet(initialConfig: config),
    );
  }

  Future<void> _openClearDataDialog() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    final CurrentDataStats stats;
    try {
      stats = await ref.read(backupRepositoryProvider).getCurrentDataStats();
    } on Object catch (error) {
      _showSnackBar('读取本地数据统计失败：$error');
      return;
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }

    if (!mounted) return;
    if (!stats.hasAnyData) {
      _showSnackBar('当前暂无可清除的数据或记录');
      return;
    }

    final action = await showDialog<_ClearDialogResult>(
      context: context,
      builder: (_) => _ClearDataDialog(stats: stats),
    );
    if (action == null || !mounted) return;

    if (action.exportBackupFirst) {
      await _exportJson();
      return;
    }

    final scope = action.scope;
    if (scope == null) return;

    setState(() => _busyBackup = true);
    try {
      await ref.read(backupRepositoryProvider).clearLocalData(scope);
      ref.invalidate(selectedCycleKeyProvider);
      ref.invalidate(includeExcludedAccountsProvider);
      if (scope == ClearDataScope.allLocalData) {
        if (ref.read(backupPortProvider) is DefaultBackupFilePort) {
          await DefaultBackupFilePort.clearExportTempCache();
        }
        ref.invalidate(todayKeyProvider);
      }
      _showSnackBar(
        scope == ClearDataScope.snapshotsAndLogsOnly
            ? '已清空历史快照与记录，现有账户已保留'
            : '已清空全部本地数据',
      );
    } on Object catch (error) {
      _showSnackBar('清除失败：$error');
    } finally {
      if (mounted) {
        setState(() => _busyBackup = false);
      }
    }
  }

  Future<void> _openAboutNotice() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('净界 (ClearAsset) v$_appVersion'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '开源协议（MIT License）',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 4),
              Text(
                'Copyright (c) 2026 ClearAsset Contributors. '
                '本应用以 MIT 协议开源，纯本地离线运行，不收集、不上传任何个人资产数据。',
              ),
              SizedBox(height: 14),
              Text(
                '第三方商标与品牌图标声明',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 4),
              Text(
                '本应用中包含的所有银行、支付平台及金融机构名称、商标与品牌图标（如微信支付、支付宝、各大商业银行等）均归其各自商标所有者所有。'
                '此类标识仅用于在用户本地设备中识别个人账户，净界（ClearAsset）与上述任何金融机构不存在隶属、赞助或官方合作关系。'
                '\n\n部分开源矢量图标素材参考自 Simple Icons（CC0-1.0）、cellier/bank-icon-cn 与 datatrans/payment-logos（CC-BY-SA-4.0）。',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final prefsAsync = ref.watch(appPreferencesProvider);
    final paydayAsync = ref.watch(paydayConfigProvider);
    final masked = ref.watch(amountMaskedProvider);
    final archivedCount =
        ref.watch(archivedAccountsProvider).value?.length ?? 0;

    final prefs = prefsAsync.value ?? const AppPreferences();
    final paydayConfig = paydayAsync.value ?? const PaydayConfig();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('settings_list'),
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            112 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('我的', style: theme.textTheme.titleLarge),
            ),
            const _SectionHeader(title: '外观与习惯'),
            _SettingsCard(
              semantic: semantic,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('外观主题', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        key: const Key('theme_mode_selector'),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.system,
                            label: Text('跟随系统'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            label: Text('浅色'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            label: Text('深色'),
                          ),
                        ],
                        selected: <ThemeMode>{prefs.themeMode},
                        onSelectionChanged: (selection) => _updatePrefs(
                          prefs.copyWith(themeMode: selection.first),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: semantic.cardBorder),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text('涨跌语义配色', style: theme.textTheme.titleMedium),
                          const Spacer(),
                          _ColorDot(color: semantic.positive, label: '涨'),
                          const SizedBox(width: 10),
                          _ColorDot(color: semantic.negative, label: '跌'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<GainLossColorScheme>(
                        key: const Key('gain_loss_scheme_selector'),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<GainLossColorScheme>(
                            value: GainLossColorScheme.greenUpRedDown,
                            label: Text('绿涨红跌'),
                          ),
                          ButtonSegment<GainLossColorScheme>(
                            value: GainLossColorScheme.redUpGreenDown,
                            label: Text('红涨绿跌'),
                          ),
                        ],
                        selected: <GainLossColorScheme>{prefs.gainLossScheme},
                        onSelectionChanged: (selection) => _updatePrefs(
                          prefs.copyWith(gainLossScheme: selection.first),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionHeader(title: '隐私与安全'),
            _SettingsCard(
              semantic: semantic,
              children: [
                SwitchListTile.adaptive(
                  key: const Key('biometric_lock_switch'),
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: const Text('生物识别解锁'),
                  subtitle: const Text('启动或切换回后台时立即遮罩资产并验证身份'),
                  value: prefs.biometricLockEnabled,
                  onChanged: (value) => _toggleBiometricLock(prefs, value),
                ),
                Divider(height: 1, color: semantic.cardBorder),
                SwitchListTile.adaptive(
                  key: const Key('hide_on_launch_switch'),
                  secondary: const Icon(Icons.visibility_off_outlined),
                  title: const Text('启动时隐藏金额'),
                  subtitle: const Text('每次打开应用默认显示 ••••••'),
                  value: prefs.hideAmountsOnLaunch,
                  onChanged: (value) => _updatePrefs(
                    prefs.copyWith(hideAmountsOnLaunch: value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionHeader(title: '账户与周期'),
            _SettingsCard(
              semantic: semantic,
              children: [
                ListTile(
                  key: const Key('archived_accounts_tile'),
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('已归档账户管理'),
                  subtitle: Text(
                    archivedCount > 0
                        ? '共 $archivedCount 个已归档账户，可恢复或彻底删除'
                        : '查看、恢复或永久删除已归档账户',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ArchivedAccountsScreen(),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('payday_settings_tile'),
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: const Text('发薪日设置'),
                  subtitle: Text(
                    paydayAsync.hasError
                        ? '加载失败，请稍后重试'
                        : _describePaydayConfig(paydayConfig, masked: masked),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: (paydayAsync.isLoading || paydayAsync.hasError)
                      ? null
                      : () => _openPaydaySettings(paydayConfig),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionHeader(title: '数据备份与导出'),
            _SettingsCard(
              semantic: semantic,
              children: [
                ListTile(
                  key: const Key('export_json_tile'),
                  leading: const Icon(Icons.upload_file_outlined),
                  title: const Text('导出完整备份 (.json)'),
                  subtitle: const Text('无损备份全部账户、历史快照、变动记录与周期配置'),
                  trailing: _busyBackup
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _busyBackup ? null : _exportJson,
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('restore_json_tile'),
                  leading: const Icon(Icons.download_for_offline_outlined),
                  title: const Text('从备份恢复 (.json)'),
                  subtitle: const Text('校验文件结构并预览数据摘要后覆盖恢复'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busyBackup ? null : _restoreJson,
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('export_csv_tile'),
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text('导出每日资产表格 (.csv)'),
                  subtitle: const Text('按自然日平铺结转明细，兼容 Excel 与 Numbers'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busyBackup ? null : _exportCsv,
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('export_ai_report_tile'),
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('导出 AI 分析报告 (.md / .json)'),
                  subtitle: const Text('无 UUID 结构化汇总，便于直接发给 AI 或脚本分析'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busyBackup ? null : _exportAiReport,
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('import_tabular_tile'),
                  leading: const Icon(Icons.file_download_outlined),
                  title: const Text('导入表格 / 外部账单 (.csv / .xlsx)'),
                  subtitle: const Text('支持净界 CSV、余额表、银行流水及微信/支付宝/钱迹倒推'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busyBackup
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ImportWizardScreen(),
                            ),
                          );
                        },
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('external_import_guide_tile'),
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('外部软件适配与导入说明'),
                  subtitle: const Text('微信、支付宝、钱迹导出指引及单日分隔与文件选择说明'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ExternalImportGuideScreen(),
                      ),
                    );
                  },
                ),
                Divider(height: 1, color: semantic.cardBorder),
                ListTile(
                  key: const Key('clear_data_tile'),
                  leading: Icon(
                    Icons.delete_sweep_outlined,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    '清除记录 / 重置数据',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  subtitle: const Text('清空历史账单快照或重置全部本地数据'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busyBackup ? null : _openClearDataDialog,
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionHeader(title: '关于与开源'),
            _SettingsCard(
              semantic: semantic,
              children: [
                ListTile(
                  key: const Key('about_notice_tile'),
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('净界 (ClearAsset)'),
                  subtitle: const Text('v$_appVersion · MIT 开源协议与第三方商标声明'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _openAboutNotice,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _describePaydayConfig(
    PaydayConfig config, {
    required bool masked,
  }) {
    if (!config.paydayEnabled) {
      return '未开启发薪周期推算';
    }
    final dayDesc = config.isLastDay
        ? '每月最后一天'
        : '每月 ${config.paydayDay ?? 1} 日';
    final weekendDesc =
        config.shiftWeekendToFriday ? '（遇周末提前至周五）' : '';
    final salaryDesc =
        config.defaultSalaryCents != null && config.defaultSalaryCents! > 0
            ? ' · 默认月薪 ${masked ? '••••••' : MoneyParser.formatCents(config.defaultSalaryCents!)}'
            : '';
    return '$dayDesc$weekendDesc$salaryDesc';
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.semantic,
    required this.children,
  });

  final SemanticColors semantic;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: semantic.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: semantic.cardBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _RestoreConfirmationDialog extends StatelessWidget {
  const _RestoreConfirmationDialog({required this.summary});

  final BackupSummary summary;

  @override
  Widget build(BuildContext context) {
    final semantic = SemanticColors.of(context);
    return AlertDialog(
      title: const Text('确认从备份恢复'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('备份版本：v${summary.schemaVersion}'),
          Text('导出时间：${summary.exportedAt}'),
          const SizedBox(height: 8),
          Text('• 账户数：${summary.accountCount}'),
          Text('• 每日快照数：${summary.snapshotCount}'),
          Text('• 变动记录数：${summary.editLogCount}'),
          Text('• 发薪周期数：${summary.payCycleCount}'),
          Text('• 周期收入/校准：${summary.adjustmentCount}'),
          const SizedBox(height: 12),
          Text(
            '恢复将覆盖当前全部本地数据，此操作不可撤销。确定继续？',
            style: TextStyle(
              color: semantic.negative,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('confirm_restore_button'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('确认覆盖恢复'),
        ),
      ],
    );
  }
}

class _PaydaySettingsSheet extends ConsumerStatefulWidget {
  const _PaydaySettingsSheet({required this.initialConfig});

  final PaydayConfig initialConfig;

  @override
  ConsumerState<_PaydaySettingsSheet> createState() =>
      _PaydaySettingsSheetState();
}

class _PaydaySettingsSheetState extends ConsumerState<_PaydaySettingsSheet> {
  late bool _enabled;
  late bool _isLastDay;
  late int _paydayDay;
  late bool _shiftWeekend;
  late final TextEditingController _salaryController;
  String? _salaryError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _enabled = widget.initialConfig.paydayEnabled;
    _isLastDay = widget.initialConfig.isLastDay;
    _paydayDay = widget.initialConfig.paydayDay ?? 15;
    _shiftWeekend = widget.initialConfig.shiftWeekendToFriday;
    final salaryCents = widget.initialConfig.defaultSalaryCents;
    _salaryController = TextEditingController(
      text: salaryCents != null && salaryCents > 0
          ? '${salaryCents ~/ 100}.${salaryCents.remainder(100).toString().padLeft(2, '0')}'
          : '',
    );
  }

  @override
  void dispose() {
    _salaryController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    int? salaryCents;
    final rawSalary = _salaryController.text.trim();
    if (rawSalary.isNotEmpty) {
      salaryCents = MoneyParser.tryParseToCents(rawSalary);
      if (salaryCents == null || salaryCents <= 0) {
        setState(() => _salaryError = '请输入有效的正数金额，或留空');
        return;
      }
    }

    setState(() {
      _salaryError = null;
      _saving = true;
    });

    final nextConfig = PaydayConfig(
      paydayEnabled: _enabled,
      paydayDay: _isLastDay ? null : _paydayDay,
      isLastDay: _isLastDay,
      shiftWeekendToFriday: _shiftWeekend,
      defaultSalaryCents: salaryCents,
    );

    try {
      final repo = ref.read(payCycleRepositoryProvider);
      await repo.saveConfig(nextConfig);
      if (nextConfig.paydayEnabled) {
        final todayKey = ref.read(todayKeyProvider);
        final cycles = await repo.getAllCycles();
        final snapshots =
            await ref.read(databaseProvider).select(ref.read(databaseProvider).balanceSnapshots).get();
        final earliest =
            ref.read(valuationEngineProvider).earliestSnapshotDate(snapshots);
        await ensureRecentPayCycles(
          todayKey: todayKey,
          config: nextConfig,
          existingCycles: cycles,
          earliestSnapshotDate: earliest,
          repo: repo,
          service: ref.read(paydayExpenseServiceProvider),
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存发薪日设置失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: FrostedContainer(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('发薪日设置', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  key: const Key('settings_payday_enabled_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('启用发薪周期推算'),
                  subtitle: const Text('关闭后仍保留历史周期与收入记录'),
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
                SwitchListTile.adaptive(
                  key: const Key('settings_payday_last_day_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('月末最后一天发薪'),
                  value: _isLastDay,
                  onChanged: (v) => setState(() => _isLastDay = v),
                ),
                if (!_isLastDay) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: const Key('settings_payday_day_dropdown'),
                    initialValue: _paydayDay,
                    decoration: InputDecoration(
                      labelText: '固定发薪日',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: [
                      for (var d = 1; d <= 28; d++)
                        DropdownMenuItem<int>(
                          value: d,
                          child: Text('每月 $d 日'),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _paydayDay = v);
                    },
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  key: const Key('settings_payday_shift_weekend_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('遇周末提前至周五'),
                  value: _shiftWeekend,
                  onChanged: (v) => setState(() => _shiftWeekend = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('settings_payday_salary_field'),
                  controller: _salaryController,
                  obscureText: ref.watch(amountMaskedProvider),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: '默认月薪（选填）',
                    prefixText: '¥ ',
                    errorText: _salaryError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('settings_payday_save_button'),
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('保存设置'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ExportDestination { saveLocally, share, copyToClipboard }

enum _AiExportFormat { markdown, json }

class _AiExportFormatSheet extends StatelessWidget {
  const _AiExportFormatSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    return Material(
      color: semantic.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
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
                      theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '选择 AI 导出格式',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            ListTile(
              key: const Key('ai_export_markdown_tile'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(Icons.description_outlined),
              title: const Text('Markdown 报告 (.md)'),
              subtitle: const Text('含口径说明、月度汇总、发薪周期与提问模板，适合直接粘贴给 AI'),
              onTap: () => Navigator.of(context).pop(_AiExportFormat.markdown),
            ),
            Divider(height: 1, color: semantic.cardBorder),
            ListTile(
              key: const Key('ai_export_json_tile'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(Icons.data_object_rounded),
              title: const Text('语义 JSON (.json)'),
              subtitle: const Text('无 UUID、元为单位、含完整结构化数组，适合 Python / 代码分析'),
              onTap: () => Navigator.of(context).pop(_AiExportFormat.json),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportActionSheet extends StatelessWidget {
  const _ExportActionSheet({
    required this.title,
    this.allowCopy = false,
  });

  final String title;
  final bool allowCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    return Material(
      color: semantic.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          ListTile(
            key: const Key('export_save_local_tile'),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: const Icon(Icons.folder_outlined),
            title: const Text('保存到手机文件（推荐）'),
            subtitle: const Text('直接存进“下载 / 文档”目录，恢复时可在文件管理中直接找到'),
            onTap: () => Navigator.of(context).pop(_ExportDestination.saveLocally),
          ),
          Divider(height: 1, color: semantic.cardBorder),
          ListTile(
            key: const Key('export_share_tile'),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: const Icon(Icons.ios_share_rounded),
            title: const Text('通过系统分享发送'),
            subtitle: const Text('发送到微信、隔空投送或其它 App'),
            onTap: () => Navigator.of(context).pop(_ExportDestination.share),
          ),
          if (allowCopy) ...[
            Divider(height: 1, color: semantic.cardBorder),
            ListTile(
              key: const Key('export_copy_clipboard_tile'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(Icons.copy_rounded),
              title: const Text('复制到剪贴板'),
              subtitle: const Text('直接粘贴到 ChatGPT / Gemini / Claude / 豆包'),
              onTap: () => Navigator.of(context)
                  .pop(_ExportDestination.copyToClipboard),
            ),
          ],
        ],
      ),
      ),
    );
  }
}

final class _ClearDialogResult {
  const _ClearDialogResult({
    this.scope,
    this.exportBackupFirst = false,
  });

  final ClearDataScope? scope;
  final bool exportBackupFirst;
}

class _ClearDataDialog extends StatefulWidget {
  const _ClearDataDialog({required this.stats});

  final CurrentDataStats stats;

  @override
  State<_ClearDataDialog> createState() => _ClearDataDialogState();
}

class _ClearDataDialogState extends State<_ClearDataDialog> {
  ClearDataScope _selectedScope = ClearDataScope.snapshotsAndLogsOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);
    final errorColor = theme.colorScheme.error;
    final stats = widget.stats;

    return AlertDialog(
      title: Text(
        '清除记录 / 重置数据',
        style: TextStyle(color: errorColor, fontWeight: FontWeight.w600),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '当前共有 ${stats.accountCount} 个账户、'
              '${stats.snapshotCount} 条历史快照、'
              '${stats.editLogCount} 条变动记录'
              '${stats.adjustmentCount > 0 ? '、${stats.adjustmentCount} 条周期调账' : ''}。',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            _ClearScopeOption(
              key: const Key('clear_scope_records_only'),
              selected: _selectedScope == ClearDataScope.snapshotsAndLogsOnly,
              title: '仅清除账单与历史记录',
              subtitle: '清空历史快照、变动日志和消费推算流水，保留现有账户及设置',
              accentColor: theme.colorScheme.primary,
              semantic: semantic,
              theme: theme,
              onTap: () => setState(
                () => _selectedScope = ClearDataScope.snapshotsAndLogsOnly,
              ),
            ),
            const SizedBox(height: 8),
            _ClearScopeOption(
              key: const Key('clear_scope_all_data'),
              selected: _selectedScope == ClearDataScope.allLocalData,
              title: '彻底清空全部本地数据',
              subtitle: '删除全部账户、快照、变动日志及设置，恢复初始空白状态',
              accentColor: errorColor,
              semantic: semantic,
              theme: theme,
              onTap: () => setState(
                () => _selectedScope = ClearDataScope.allLocalData,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: errorColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: errorColor.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: errorColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '所有数据仅保存在手机本地，清除后不可恢复，建议先导出备份。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: errorColor,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('clear_data_backup_first_button'),
          onPressed: () => Navigator.of(context).pop(
            const _ClearDialogResult(exportBackupFirst: true),
          ),
          child: const Text('先导出备份'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('clear_data_confirm_button'),
          style: FilledButton.styleFrom(
            backgroundColor: errorColor,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(
            _ClearDialogResult(scope: _selectedScope),
          ),
          child: const Text('确认清除'),
        ),
      ],
    );
  }
}

class _ClearScopeOption extends StatelessWidget {
  const _ClearScopeOption({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.semantic,
    required this.theme,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final Color accentColor;
  final SemanticColors semantic;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accentColor.withValues(alpha: 0.08)
          : theme.scaffoldBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? accentColor : semantic.cardBorder,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected
                    ? accentColor
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
