import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:clear_asset/app/app.dart';
import 'package:clear_asset/app/navigation_shell.dart';
import 'package:clear_asset/core/theme/app_colors.dart';
import 'package:clear_asset/core/theme/app_theme.dart';
import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/backup_repository.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/archived_accounts_screen.dart';
import 'package:clear_asset/features/settings/external_import_guide_screen.dart';
import 'package:clear_asset/features/settings/import_wizard_screen.dart';
import 'package:clear_asset/features/settings/privacy_lock_gate.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBiometricAuthenticator implements BiometricAuthenticator {
  bool supported = true;
  bool authResult = true;
  int authenticateCalls = 0;
  Completer<bool>? pendingCompleter;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> authenticate({required String reason}) async {
    authenticateCalls++;
    final completer = pendingCompleter;
    if (completer != null) {
      pendingCompleter = null;
      return completer.future;
    }
    return authResult;
  }
}

class _FakeBackupFilePort implements BackupFilePort {
  String? lastExportedFileName;
  String? lastExportedContent;
  String? lastExportedMimeType;
  bool lastSavedLocally = false;
  bool lastShared = false;
  PickedFileData? nextPickedFile;

  @override
  Future<bool> saveFileLocally({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
  }) async {
    lastSavedLocally = true;
    lastExportedFileName = fileName;
    lastExportedContent = utf8.decode(bytes);
    lastExportedMimeType = mimeType;
    return true;
  }

  @override
  Future<void> shareFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? subject,
  }) async {
    lastShared = true;
    lastExportedFileName = fileName;
    lastExportedContent = utf8.decode(bytes);
    lastExportedMimeType = mimeType;
  }

  @override
  Future<PickedFileData?> pickFile({String? dialogTitle}) async => nextPickedFile;
}

void main() {
  const todayKey = '2026-12-12';
  late AppDatabase db;
  late AccountRepository accountRepo;
  late SettingsRepository settingsRepo;
  late PayCycleRepository payCycleRepo;
  late BackupRepository backupRepo;
  late _FakeBiometricAuthenticator fakeAuth;
  late _FakeBackupFilePort fakeBackupPort;
  bool dbClosed = false;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    dbClosed = false;
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    settingsRepo = SettingsRepository(db);
    payCycleRepo = PayCycleRepository(db);
    backupRepo = BackupRepository(db);
    fakeAuth = _FakeBiometricAuthenticator();
    fakeBackupPort = _FakeBackupFilePort();
  });

  tearDown(() async {
    if (!dbClosed) {
      await db.close().timeout(const Duration(seconds: 2), onTimeout: () {});
    }
  });

  Future<void> cleanupTreeAndDb(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    dbClosed = true;
    await tester.runAsync(() => db.close());
  }

  Future<void> pumpClearAssetApp(
    WidgetTester tester, {
    String today = todayKey,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayKeyProvider.overrideWithValue(today),
          biometricAuthenticatorProvider.overrideWithValue(fakeAuth),
          backupPortProvider.overrideWithValue(fakeBackupPort),
        ],
        child: const ClearAssetApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollAndTap(
    WidgetTester tester,
    Finder target, {
    Finder? scrollable,
  }) async {
    final targetScrollable = (scrollable ?? find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: targetScrollable,
    );
    Scrollable.ensureVisible(
      tester.element(target),
      alignment: 0.3,
    );
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Toggling ThemeMode and GainLossColorScheme updates AppTheme and persists to SettingsRepository',
    (tester) async {
      await pumpClearAssetApp(tester);

      // Navigate to Settings tab ('我的')
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();

      // Switch ThemeMode to Dark ('深色')
      await scrollAndTap(
        tester,
        find.text('深色'),
        scrollable: find.descendant(
          of: find.byKey(const Key('settings_list')),
          matching: find.byType(Scrollable),
        ),
      );

      final appWidget = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appWidget.themeMode, ThemeMode.dark);

      final ctxAfterDark = tester.element(find.byKey(const Key('settings_list')));
      expect(Theme.of(ctxAfterDark).brightness, Brightness.dark);
      expect(
        SemanticColors.of(ctxAfterDark).positive,
        AppColors.darkGreen,
      );

      // Switch GainLossColorScheme to Red-Up / Green-Down ('红涨绿跌')
      await scrollAndTap(
        tester,
        find.text('红涨绿跌'),
        scrollable: find.descendant(
          of: find.byKey(const Key('settings_list')),
          matching: find.byType(Scrollable),
        ),
      );

      final ctxAfterScheme =
          tester.element(find.byKey(const Key('settings_list')));
      expect(
        SemanticColors.of(ctxAfterScheme).positive,
        AppColors.darkRed,
      );
      expect(
        SemanticColors.of(ctxAfterScheme).negative,
        AppColors.darkGreen,
      );

      final savedPrefs = await tester.runAsync(settingsRepo.getPreferences);
      expect(savedPrefs?.themeMode, ThemeMode.dark);
      expect(
        savedPrefs?.gainLossScheme,
        GainLossColorScheme.redUpGreenDown,
      );

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'PrivacyLockGate blocks UI when enabled until injected authenticator returns true, and shows privacy overlay on lifecycle pause',
    (tester) async {
      await tester.runAsync(() async {
        await settingsRepo.updatePreferences(
          const AppPreferences(biometricLockEnabled: true),
        );
      });
      fakeAuth.authResult = false;

      await pumpClearAssetApp(tester);

      // Shield is displayed and blocks underlying NavigationShell interactions
      expect(find.byKey(const Key('privacy_lock_shield')), findsOneWidget);
      expect(find.text('净界已锁定'), findsOneWidget);
      expect(find.byKey(const Key('privacy_unlock_button')), findsOneWidget);

      // Attempting to tap NavigationShell tab behind shield does nothing
      await tester.tap(find.text('图表'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacy_lock_shield')), findsOneWidget);

      // Now allow biometric auth and tap unlock
      fakeAuth.authResult = true;
      await tester.tap(find.byKey(const Key('privacy_unlock_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('privacy_lock_shield')), findsNothing);
      expect(find.byType(NavigationShell), findsOneWidget);

      // Backgrounding immediately shows privacy curtain to prevent app-switcher leaks
      fakeAuth.authResult = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(const Key('privacy_lock_shield')), findsOneWidget);
      expect(find.text('净界已锁定'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      // Resuming with auth failure keeps shield up until unlocked
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacy_lock_shield')), findsOneWidget);

      // Succeeding auth unlocks again
      fakeAuth.authResult = true;
      await tester.tap(find.byKey(const Key('privacy_unlock_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacy_lock_shield')), findsNothing);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'PrivacyLockGate renders child directly when disabled and invalidates todayKeyProvider on resume',
    (tester) async {
      var observedDay = '2026-12-12';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayKeyProvider.overrideWith((ref) => observedDay),
            biometricAuthenticatorProvider.overrideWithValue(fakeAuth),
          ],
          child: MaterialApp(
            theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
            builder: (context, child) => PrivacyLockGate(
              child: child ?? const SizedBox.shrink(),
            ),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Text('DAY:${ref.watch(todayKeyProvider)}'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DAY:2026-12-12'), findsOneWidget);
      expect(find.byKey(const Key('privacy_lock_shield')), findsNothing);
      expect(fakeAuth.authenticateCalls, 0);

      observedDay = '2026-12-13';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('DAY:2026-12-13'), findsOneWidget);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'ArchivedAccountsScreen restores an archived account back to active list and supports log preview and hard delete',
    (tester) async {
      late String restoreId;
      late String deleteId;
      await tester.runAsync(() async {
        restoreId = await accountRepo.createAccount(
          name: '旧招行卡',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 250000,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 10),
        );
        await accountRepo.archiveAccountWithZero(
          restoreId,
          archiveDateKey: todayKey,
          now: DateTime(2026, 12, 12, 10),
        );

        deleteId = await accountRepo.createAccount(
          name: '废弃钱包',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF10B981,
          initialBalanceCents: 0,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 11),
        );
        await accountRepo.archiveAccountWithZero(
          deleteId,
          archiveDateKey: todayKey,
          now: DateTime(2026, 12, 12, 11),
        );
      });

      await pumpClearAssetApp(tester);

      // Navigate to Settings -> Archived Accounts
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      await scrollAndTap(
        tester,
        find.byKey(const Key('archived_accounts_tile')),
        scrollable: find.descendant(
          of: find.byKey(const Key('settings_list')),
          matching: find.byType(Scrollable),
        ),
      );

      expect(find.byType(ArchivedAccountsScreen), findsOneWidget);
      expect(find.text('旧招行卡'), findsOneWidget);
      expect(find.text('废弃钱包'), findsOneWidget);

      // View edit logs for 旧招行卡
      await tester.tap(find.byKey(Key('view_logs_$restoreId')));
      await tester.pumpAndSettle();
      expect(find.text('归档清零'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Restore 旧招行卡
      await tester.tap(find.byKey(Key('restore_account_$restoreId')));
      await tester.pumpAndSettle();

      expect(find.text('旧招行卡'), findsNothing);
      final activeAfterRestore =
          await tester.runAsync(() => accountRepo.watchActiveAccounts().first);
      expect(activeAfterRestore?.map((a) => a.id), contains(restoreId));

      // Permanently delete 废弃钱包 with destructive confirmation
      await tester.tap(find.byKey(Key('hard_delete_$deleteId')));
      await tester.pumpAndSettle();
      expect(find.text('永久删除账户'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_hard_delete_button')));
      await tester.pumpAndSettle();

      expect(find.text('废弃钱包'), findsNothing);
      final allAccounts = await tester.runAsync(accountRepo.getAllAccounts);
      expect(allAccounts?.any((a) => a.id == deleteId), isFalse);

      // Navigate back to Assets tab and verify restored account is visible
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('资产'));
      await tester.pumpAndSettle();
      expect(find.text('旧招行卡'), findsOneWidget);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'SettingsScreen checks biometric support, initializes hideAmountsOnLaunch, edits payday, and handles backup validation',
    (tester) async {
      await tester.runAsync(() async {
        await settingsRepo.updatePreferences(
          const AppPreferences(hideAmountsOnLaunch: true),
        );
        await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 100000,
          initialDateKey: todayKey,
          now: DateTime(2026, 12, 12, 9),
        );
      });

      fakeAuth.supported = false;
      await pumpClearAssetApp(tester);

      // Initial amount is masked on launch
      expect(find.text(AmountText.maskedPlaceholder), findsWidgets);

      // Navigate to Settings
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();

      final settingsScrollable = find.descendant(
        of: find.byKey(const Key('settings_list')),
        matching: find.byType(Scrollable),
      );

      // Biometric lock refuses when unsupported
      await scrollAndTap(
        tester,
        find.byKey(const Key('biometric_lock_switch')),
        scrollable: settingsScrollable,
      );
      expect(find.textContaining('不支持'), findsOneWidget);
      var prefs = await tester.runAsync(settingsRepo.getPreferences);
      expect(prefs?.biometricLockEnabled, isFalse);

      // Open Payday settings sheet and save payday on 15th
      await scrollAndTap(
        tester,
        find.byKey(const Key('payday_settings_tile')),
        scrollable: settingsScrollable,
      );
      await tester.tap(find.byKey(const Key('settings_payday_enabled_switch')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('settings_payday_salary_field')),
        '12000',
      );
      await tester.tap(find.byKey(const Key('settings_payday_save_button')));
      await tester.pumpAndSettle();

      final paydayCfg = await tester.runAsync(payCycleRepo.getConfig);
      expect(paydayCfg?.paydayEnabled, isTrue);
      expect(paydayCfg?.defaultSalaryCents, 1200000);

      // Export CSV via SAF local save sheet
      await scrollAndTap(
        tester,
        find.byKey(const Key('export_csv_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.byKey(const Key('export_save_local_tile')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_save_local_tile')));
      await tester.pumpAndSettle();
      expect(fakeBackupPort.lastSavedLocally, isTrue);
      expect(fakeBackupPort.lastExportedFileName, endsWith('.csv'));
      expect(fakeBackupPort.lastExportedContent, contains('招商银行'));

      // Invalid JSON restore shows graceful SnackBar
      fakeBackupPort.nextPickedFile = PickedFileData(
        fileName: 'bad.json',
        bytes: Uint8List.fromList(utf8.encode('{"schemaVersion": 999}')),
      );
      await scrollAndTap(
        tester,
        find.byKey(const Key('restore_json_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.textContaining('校验失败'), findsOneWidget);

      // Valid JSON restore shows BackupSummary dialog and restores
      final validJson = await tester.runAsync(() => backupRepo.exportJson());
      fakeBackupPort.nextPickedFile = PickedFileData(
        fileName: 'clearasset-backup.json',
        bytes: Uint8List.fromList(utf8.encode(validJson!)),
      );
      await scrollAndTap(
        tester,
        find.byKey(const Key('restore_json_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.byKey(const Key('confirm_restore_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_restore_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('恢复成功'), findsOneWidget);

      // External import guide opens cleanly
      await scrollAndTap(
        tester,
        find.byKey(const Key('external_import_guide_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.byType(ExternalImportGuideScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Import wizard opens, previews CSV snapshots, and commits to DB
      fakeBackupPort.nextPickedFile = PickedFileData(
        fileName: 'custom_balances.csv',
        bytes: Uint8List.fromList(
          utf8.encode('日期,微信零钱\n2026-12-10,500.00\n2026-12-11,650.00'),
        ),
      );
      await scrollAndTap(
        tester,
        find.byKey(const Key('import_tabular_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.byType(ImportWizardScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('pick_tabular_file_button')));
      await tester.pumpAndSettle();
      expect(find.text('微信零钱'), findsOneWidget);

      final wizardScrollable = find
          .descendant(
            of: find.byKey(const Key('import_wizard_list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await scrollAndTap(
        tester,
        find.byKey(const Key('confirm_tabular_import_button')),
        scrollable: wizardScrollable,
      );
      expect(find.byType(ImportWizardScreen), findsNothing);
      final accountsAfterImport = await tester.runAsync(accountRepo.getAllAccounts);
      expect(accountsAfterImport?.any((a) => a.name == '微信零钱'), isTrue);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'ImportWizardScreen unchecks unassigned Qianji rows by default, hides Mode B banner, and shows snapshot preview',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await pumpClearAssetApp(tester, today: '2026-12-13');

      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();

      fakeBackupPort.nextPickedFile = PickedFileData(
        fileName: 'qianji_mixed_unassigned.csv',
        bytes: Uint8List.fromList(
          utf8.encode(
            '时间,分类,类型,金额,账户1,账户2,备注\n'
            '2026-12-12 15:00:00,其它,支出,100.00,固定收益,,平账(400.0 ~ 0.0)\n'
            '2024-04-26 19:29:02,餐饮,支出,25.00,,,外卖\n',
          ),
        ),
      );

      final settingsScrollable = find
          .descendant(
            of: find.byKey(const Key('settings_list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await scrollAndTap(
        tester,
        find.byKey(const Key('import_tabular_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.byType(ImportWizardScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('pick_tabular_file_button')));
      await tester.pumpAndSettle();

      expect(find.text('账户映射与预览 (1/2)'), findsOneWidget);
      expect(find.text('固定收益'), findsOneWidget);
      expect(find.text('未指定账户'), findsOneWidget);
      expect(find.textContaining('快照预览：2026-12-12 余额 ¥0.00'), findsOneWidget);
      expect(find.textContaining('原账单未填账户名，默认跳过'), findsOneWidget);
      // Mode B caveat banner stays hidden because only the unchecked unassigned account is Mode B.
      expect(find.textContaining('当前为流水账单，按自然日归并后通过基准日余额倒推历史快照'), findsNothing);

      final wizardScrollable = find
          .descendant(
            of: find.byKey(const Key('import_wizard_list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await scrollAndTap(
        tester,
        find.byKey(const Key('confirm_tabular_import_button')),
        scrollable: wizardScrollable,
      );
      expect(find.byType(ImportWizardScreen), findsNothing);

      final accounts = await tester.runAsync(accountRepo.getAllAccounts);
      expect(accounts?.map((a) => a.name).toList(), ['固定收益']);
      expect(accounts?.single.category, 'investment');

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'ArchivedAccountsScreen renders cleanly without horizontal overflow on 360x780 narrow viewport',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late String archivedId;
      await tester.runAsync(() async {
        archivedId = await accountRepo.createAccount(
          name: '招商银行工资卡（已停用）',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 123456,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 9),
        );
        await accountRepo.archiveAccountWithZero(
          archivedId,
          archiveDateKey: todayKey,
          now: DateTime(2026, 12, 12, 9),
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayKeyProvider.overrideWithValue(todayKey),
          ],
          child: MaterialApp(
            theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
            home: const ArchivedAccountsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(Key('view_logs_$archivedId')), findsOneWidget);
      expect(find.byKey(Key('hard_delete_$archivedId')), findsOneWidget);
      expect(find.byKey(Key('restore_account_$archivedId')), findsOneWidget);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'PrivacyLockGate unlocks cleanly after paused -> resumed while authenticate() is in-flight',
    (tester) async {
      await tester.runAsync(() async {
        await settingsRepo.updatePreferences(
          const AppPreferences(biometricLockEnabled: true),
        );
      });
      final authCompleter = Completer<bool>();
      fakeAuth.pendingCompleter = authCompleter;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayKeyProvider.overrideWithValue(todayKey),
            biometricAuthenticatorProvider.overrideWithValue(fakeAuth),
            backupPortProvider.overrideWithValue(fakeBackupPort),
          ],
          child: const ClearAssetApp(),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(fakeAuth.authenticateCalls, 1);
      expect(find.byKey(const Key('privacy_lock_shield')), findsOneWidget);
      expect(find.text('验证中...'), findsOneWidget);

      // Simulate Android launching device PIN/pattern Activity (pauses MainActivity)
      // and returning back to MainActivity before/around authenticate() completing.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      authCompleter.complete(true);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('privacy_lock_shield')), findsNothing);
      expect(find.byType(NavigationShell), findsOneWidget);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'Clear data dialog supports backup-first shortcut, records-only clear (preserving accounts), and full reset',
    (tester) async {
      await accountRepo.createAccount(
        name: '招商银行',
        category: AssetCategory.liquid,
        iconKey: 'cmb',
        accentColor: 0xFFE60012,
        initialBalanceCents: 100000,
        initialDateKey: todayKey,
      );

      await pumpClearAssetApp(tester);
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();

      // 1. Open clear dialog -> test backup-first shortcut
      await scrollAndTap(tester, find.byKey(const Key('clear_data_tile')));
      expect(find.text('清除记录 / 重置数据'), findsAtLeastNWidgets(2));
      expect(find.byKey(const Key('clear_scope_records_only')), findsOneWidget);
      expect(find.byKey(const Key('clear_scope_all_data')), findsOneWidget);

      await tester.tap(find.byKey(const Key('clear_data_backup_first_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('export_save_local_tile')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_save_local_tile')));
      await tester.pumpAndSettle();
      expect(fakeBackupPort.lastSavedLocally, isTrue);

      // 2. Default option (records only): clears snapshots while preserving account
      await scrollAndTap(tester, find.byKey(const Key('clear_data_tile')));
      await tester.tap(find.byKey(const Key('clear_data_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.text('已清空历史快照与记录，现有账户已保留'), findsOneWidget);

      var stats = await backupRepo.getCurrentDataStats();
      expect(stats.accountCount, 1);
      expect(stats.snapshotCount, 0);
      expect(stats.editLogCount, 0);

      // 3. Full reset option: clears accounts as well
      await scrollAndTap(tester, find.byKey(const Key('clear_data_tile')));
      await tester.tap(find.byKey(const Key('clear_scope_all_data')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('clear_data_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.text('已清空全部本地数据'), findsOneWidget);

      stats = await backupRepo.getCurrentDataStats();
      expect(stats.hasAnyData, isFalse);

      // 4. Empty DB shows friendly snackbar instead of opening dialog
      await scrollAndTap(tester, find.byKey(const Key('clear_data_tile')));
      expect(find.text('当前暂无可清除的数据或记录'), findsOneWidget);
      expect(find.byKey(const Key('clear_data_confirm_button')), findsNothing);

      await cleanupTreeAndDb(tester);
    },
  );

  testWidgets(
    'AI analysis report tile opens format picker and supports Markdown & JSON exports with clipboard option',
    (tester) async {
      await accountRepo.createAccount(
        name: '招商银行',
        category: AssetCategory.liquid,
        iconKey: 'cmb',
        accentColor: 0xFFE60012,
        initialBalanceCents: 123456,
        initialDateKey: todayKey,
      );

      await pumpClearAssetApp(tester);
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();

      // 1. Export Markdown report locally.
      await scrollAndTap(tester, find.byKey(const Key('export_ai_report_tile')));
      expect(find.byKey(const Key('ai_export_markdown_tile')), findsOneWidget);
      expect(find.byKey(const Key('ai_export_json_tile')), findsOneWidget);

      await tester.tap(find.byKey(const Key('ai_export_markdown_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('export_copy_clipboard_tile')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_save_local_tile')));
      await tester.pumpAndSettle();

      expect(fakeBackupPort.lastSavedLocally, isTrue);
      expect(fakeBackupPort.lastExportedFileName, 'clearasset-ai-report-$todayKey.md');
      expect(fakeBackupPort.lastExportedContent, contains('1234.56'));

      // 2. Export semantic JSON report locally.
      await scrollAndTap(tester, find.byKey(const Key('export_ai_report_tile')));
      await tester.tap(find.byKey(const Key('ai_export_json_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('export_copy_clipboard_tile')), findsOneWidget);
      await tester.tap(find.byKey(const Key('export_save_local_tile')));
      await tester.pumpAndSettle();

      expect(fakeBackupPort.lastExportedFileName, 'clearasset-ai-report-$todayKey.json');
      expect(fakeBackupPort.lastExportedContent, contains('"clearasset-ai-report"'));

      // 3. Copy to clipboard works on AI export sheet.
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await scrollAndTap(tester, find.byKey(const Key('export_ai_report_tile')));
      await tester.tap(find.byKey(const Key('ai_export_markdown_tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('export_copy_clipboard_tile')));
      await tester.pumpAndSettle();
      expect(copiedText, contains('# 净界（ClearAsset）个人资产分析报告'));
      expect(find.text('已复制到剪贴板，可直接粘贴给 AI'), findsOneWidget);

      // 4. Lossless JSON & daily CSV sheets do NOT show clipboard option.
      await scrollAndTap(tester, find.byKey(const Key('export_json_tile')));
      expect(find.byKey(const Key('export_copy_clipboard_tile')), findsNothing);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await scrollAndTap(tester, find.byKey(const Key('export_csv_tile')));
      expect(find.byKey(const Key('export_copy_clipboard_tile')), findsNothing);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await cleanupTreeAndDb(tester);
    },
  );
}
