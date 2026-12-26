import 'dart:convert';
import 'dart:typed_data';

import 'package:clear_asset/app/app.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/privacy_lock_gate.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _NoopBiometricAuthenticator implements BiometricAuthenticator {
  @override
  Future<bool> isSupported() async => false;

  @override
  Future<bool> authenticate({required String reason}) async => true;
}

class _InMemoryBackupFilePort implements BackupFilePort {
  final Map<String, String> exportedFiles = <String, String>{};
  String? lastExportedJson;
  PickedFileData? nextPickedFile;

  @override
  Future<bool> saveFileLocally({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
  }) async {
    final content = utf8.decode(bytes);
    exportedFiles[fileName] = content;
    if (fileName.endsWith('.json')) {
      lastExportedJson = content;
    }
    return true;
  }

  @override
  Future<void> shareFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? subject,
  }) async {
    final content = utf8.decode(bytes);
    exportedFiles[fileName] = content;
    if (fileName.endsWith('.json')) {
      lastExportedJson = content;
    }
  }

  @override
  Future<PickedFileData?> pickFile({String? dialogTitle}) async => nextPickedFile;
}

void main() {
  const todayKey = '2026-12-12';
  late AppDatabase db;
  late _InMemoryBackupFilePort backupPort;
  bool dbClosed = false;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    dbClosed = false;
    db = AppDatabase(NativeDatabase.memory());
    backupPort = _InMemoryBackupFilePort();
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

  Future<void> createAccountViaUi(
    WidgetTester tester, {
    required String name,
    required String presetKey,
    String? bankKey,
    required String initialAmount,
  }) async {
    await tester.tap(find.byKey(const Key('add_account_button')));
    await tester.pumpAndSettle();

    final pickerScrollable = find
        .descendant(
          of: find.byKey(const Key('category_picker_list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await scrollAndTap(
      tester,
      find.byKey(Key('picker_preset_$presetKey')),
      scrollable: pickerScrollable,
    );

    if (bankKey != null) {
      await tester.tap(find.byKey(Key('bank_option_$bankKey')));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byKey(const Key('account_name_field')), name);
    await tester.enterText(
      find.byKey(const Key('account_initial_balance_field')),
      initialAmount,
    );

    final formScrollable = find.descendant(
      of: find.byKey(const Key('account_form_list')),
      matching: find.byType(Scrollable),
    );
    await scrollAndTap(
      tester,
      find.byKey(const Key('account_save_button')),
      scrollable: formScrollable,
    );
  }

  Future<void> editAccountBalanceViaUi(
    WidgetTester tester, {
    required String accountName,
    required String newAmount,
    String? note,
    int? backfillDayOfMonth,
  }) async {
    final assetsScrollable = find.descendant(
      of: find.byKey(const Key('assets_home_list')),
      matching: find.byType(Scrollable),
    );
    await scrollAndTap(
      tester,
      find.text(accountName),
      scrollable: assetsScrollable,
    );

    if (backfillDayOfMonth != null) {
      await tester.tap(find.byKey(const Key('balance_date_chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('$backfillDayOfMonth').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(
      find.byKey(const Key('balance_amount_field')),
      newAmount,
    );
    if (note != null) {
      await tester.enterText(
        find.byKey(const Key('balance_note_field')),
        note,
      );
    }

    await tester.tap(find.byKey(const Key('balance_save_button')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'End-to-end journey: accounts, intraday transfer, historical backfill, analytics, payday expense, JSON backup/wipe/restore',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayKeyProvider.overrideWithValue(todayKey),
            biometricAuthenticatorProvider
                .overrideWithValue(_NoopBiometricAuthenticator()),
            backupPortProvider.overrideWithValue(backupPort),
          ],
          child: const ClearAssetApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Create CMB (liquid), WeChat (liquid), Fund (investment), Credit Card (liability)
      await createAccountViaUi(
        tester,
        name: '招商银行',
        presetKey: 'bank_card',
        bankKey: 'cmb',
        initialAmount: '10000',
      );
      await createAccountViaUi(
        tester,
        name: '微信',
        presetKey: 'wechat',
        initialAmount: '2000',
      );
      await createAccountViaUi(
        tester,
        name: '沪深300基金',
        presetKey: 'fund',
        initialAmount: '5000',
      );
      await createAccountViaUi(
        tester,
        name: '招行信用卡',
        presetKey: 'credit_card',
        bankKey: 'cmb',
        initialAmount: '1500',
      );

      // Net Worth = 10000 + 2000 + 5000 - 1500 = 15500
      expect(find.text('¥15,500.00'), findsOneWidget);

      // 2. Same-day intraday transfer updates (CMB 10000->9000, WeChat 2000->3000)
      await editAccountBalanceViaUi(
        tester,
        accountName: '招商银行',
        newAmount: '9000',
        note: '转出到微信',
      );
      await editAccountBalanceViaUi(
        tester,
        accountName: '微信',
        newAmount: '3000',
        note: '招行转入',
      );

      // Intraday transfer preserves Net Worth = ¥15,500.00
      expect(find.text('¥15,500.00'), findsOneWidget);

      final snapshotsBeforeBackfill =
          await tester.runAsync(() => db.select(db.balanceSnapshots).get());
      // Exactly 1 snapshot per account on 2026-12-12 (no duplicates)
      expect(snapshotsBeforeBackfill?.length, 4);

      final editLogs =
          await tester.runAsync(() => db.select(db.balanceEditLogs).get());
      expect(editLogs?.length, 6);

      // 3. Backfill historical day 2026-12-09 (CMB 5000, WeChat 1000 -> liquid net 6000)
      await editAccountBalanceViaUi(
        tester,
        accountName: '招商银行',
        newAmount: '5000',
        backfillDayOfMonth: 9,
      );
      await editAccountBalanceViaUi(
        tester,
        accountName: '微信',
        newAmount: '1000',
        backfillDayOfMonth: 9,
      );

      // Today's Net Worth remains ¥15,500.00
      expect(find.text('¥15,500.00'), findsOneWidget);

      // 4. Verify Analytics Trends & Monthly Summary
      await tester.tap(find.text('图表'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trend_chart_card')), findsOneWidget);
      final trendScrollable = find.descendant(
        of: find.byKey(const Key('trend_structure_list')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('account_ranking_card')),
        250,
        scrollable: trendScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('account_ranking_card')),
          matching: find.text('招商银行'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('总结'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('monthly_summary_hero_card')), findsOneWidget);
      expect(find.text('¥15,500.00'), findsWidgets);

      // 5. Configure Payday (10th): Dec 9 = 6000, Dec 12 = 10500 (+4500 liquid delta).
      // Before excluding salary -> negative spending warning (-4500); exclude actual 10000 salary -> 5500 real spending & 45.0% savings rate!
      await tester.tap(find.text('消费推算'));
      await tester.pumpAndSettle();

      final paydayScrollable = find.descendant(
        of: find.byKey(const Key('payday_expense_list')),
        matching: find.byType(Scrollable),
      );
      expect(find.byKey(const Key('payday_onboarding_card')), findsOneWidget);
      await scrollAndTap(
        tester,
        find.byKey(const Key('payday_day_dropdown')),
        scrollable: paydayScrollable,
      );
      await tester.tap(find.text('每月 10 日').last);
      await tester.pumpAndSettle();

      await scrollAndTap(
        tester,
        find.text('启用发薪周期推算'),
        scrollable: paydayScrollable,
      );

      final spendingHero = find.byKey(const Key('payday_spending_hero_card'));
      expect(spendingHero, findsOneWidget);
      expect(find.byKey(const Key('negative_spending_banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('quick_add_exclusion_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('adjustment_amount_field')),
        '10000',
      );
      await tester.tap(find.text('保存记录'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('negative_spending_banner')), findsNothing);
      expect(find.text('储蓄率 45.0%'), findsOneWidget);
      expect(
        find.descendant(
          of: spendingHero,
          matching: find.text('¥5,500.00'),
        ),
        findsWidgets,
      );

      // 6. Export JSON -> Wipe DB -> Restore JSON -> Verify exact original Net Worth
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();

      final settingsScrollable = find.descendant(
        of: find.byKey(const Key('settings_list')),
        matching: find.byType(Scrollable),
      );
      await scrollAndTap(
        tester,
        find.byKey(const Key('export_json_tile')),
        scrollable: settingsScrollable,
      );
      await tester.tap(find.byKey(const Key('export_save_local_tile')));
      await tester.pumpAndSettle();
      expect(backupPort.lastExportedJson, isNotNull);

      // Wipe all 6 tables in DB
      await tester.runAsync(() async {
        await db.transaction(() async {
          await db.delete(db.cycleAdjustments).go();
          await db.delete(db.balanceEditLogs).go();
          await db.delete(db.balanceSnapshots).go();
          await db.delete(db.payCycles).go();
          await db.delete(db.accounts).go();
          await db.delete(db.appSettings).go();
        });
      });
      await tester.pumpAndSettle();

      // Confirm Assets tab reflects wiped DB (¥0.00)
      await tester.tap(find.text('资产'));
      await tester.pumpAndSettle();
      expect(find.text('¥0.00'), findsWidgets);
      expect(find.text('招商银行'), findsNothing);

      // Restore exported JSON from Settings
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      backupPort.nextPickedFile = PickedFileData(
        fileName: 'clearasset-backup.json',
        bytes: Uint8List.fromList(utf8.encode(backupPort.lastExportedJson!)),
      );

      await scrollAndTap(
        tester,
        find.byKey(const Key('restore_json_tile')),
        scrollable: settingsScrollable,
      );
      expect(find.byKey(const Key('confirm_restore_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_restore_button')));
      await tester.pumpAndSettle();

      // Verify Assets tab shows exact original Net Worth ¥15,500.00 & all 4 accounts
      await tester.tap(find.text('资产'));
      await tester.pumpAndSettle();
      expect(find.text('¥15,500.00'), findsOneWidget);
      expect(find.text('招商银行'), findsOneWidget);
      expect(find.text('微信'), findsOneWidget);
      expect(find.text('沪深300基金'), findsOneWidget);
      expect(find.text('招行信用卡'), findsOneWidget);

      // Verify privacy eye toggle works end-to-end too
      await tester.tap(find.byKey(const Key('eye_toggle_button')));
      await tester.pumpAndSettle();
      expect(find.text(AmountText.maskedPlaceholder), findsWidgets);

      await cleanupTreeAndDb(tester);
    },
  );
}
