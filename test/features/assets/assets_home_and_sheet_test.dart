import 'package:clear_asset/app/navigation_shell.dart';
import 'package:clear_asset/core/theme/app_theme.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/assets/account_category_picker_screen.dart';
import 'package:clear_asset/features/assets/account_form_screen.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/assets/balance_edit_sheet.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const todayKey = '2026-12-12';
  late AppDatabase db;
  late AccountRepository accountRepo;
  late SnapshotRepository snapshotRepo;
  bool dbClosed = false;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    dbClosed = false;
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    snapshotRepo = SnapshotRepository(db);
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

  Future<void> pumpShell(
    WidgetTester tester, {
    Widget? home,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayKeyProvider.overrideWithValue(todayKey),
        ],
        child: MaterialApp(
          theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
          home: home ?? const NavigationShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollAndTap(
    WidgetTester tester,
    Finder target,
    Finder scrollable,
  ) async {
    await tester.scrollUntilVisible(target, 200, scrollable: scrollable);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> seedSamplePortfolio() async {
    final now = DateTime(2026, 12, 12, 10, 0);
    await accountRepo.createAccount(
      name: '招商银行',
      category: AssetCategory.liquid,
      iconKey: 'cmb',
      accentColor: 0xFFE60012,
      initialBalanceCents: 1845050,
      initialDateKey: todayKey,
      now: now,
    );
    await accountRepo.createAccount(
      name: '微信',
      category: AssetCategory.liquid,
      iconKey: 'wechat',
      accentColor: 0xFF07C160,
      initialBalanceCents: 1023000,
      initialDateKey: todayKey,
      now: now.add(const Duration(minutes: 1)),
    );
    await accountRepo.createAccount(
      name: '沪深300基金',
      category: AssetCategory.investment,
      iconKey: 'fund',
      accentColor: 0xFF7C3AED,
      initialBalanceCents: 1400000,
      initialDateKey: todayKey,
      now: now.add(const Duration(minutes: 2)),
    );
    await accountRepo.createAccount(
      name: '招行信用卡',
      category: AssetCategory.liability,
      iconKey: 'credit_card',
      accentColor: 0xFFE11D48,
      initialBalanceCents: 252000,
      initialDateKey: todayKey,
      now: now.add(const Duration(minutes: 3)),
    );
  }

  group('NavigationShell & AssetsHomeScreen', () {
    testWidgets(
      'AssetsHomeScreen renders Net Worth, Total Asset, Total Liability, grouped macro categories, and does NOT render any monthly delta pill under Net Worth',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        // 3-tab floating frosted capsule bottom bar
        expect(
          find.descendant(
            of: find.byType(FrostedContainer),
            matching: find.text('资产'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(FrostedContainer),
            matching: find.text('图表'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(FrostedContainer),
            matching: find.text('我的'),
          ),
          findsOneWidget,
        );

        // Hero Net Worth card: 18450.50 + 10230.00 + 14000.00 - 2520.00 = 40160.50
        expect(find.text('净资产'), findsOneWidget);
        expect(find.text('¥40,160.50'), findsOneWidget);
        expect(find.text('总资产'), findsOneWidget);
        expect(find.text('¥42,680.50'), findsOneWidget);
        expect(find.text('负债'), findsNWidgets(2)); // summary label + section header
        expect(find.text('¥2,520.00'), findsNWidgets(3)); // hero + section subtotal + row

        // Macro category section headers and subtotals
        expect(find.text('流动资金'), findsOneWidget);
        expect(find.text('¥28,680.50'), findsOneWidget);
        expect(find.text('投资理财'), findsOneWidget);
        expect(find.text('¥14,000.00'), findsNWidgets(2)); // subtotal + row

        // Accounts rendered
        expect(find.text('招商银行'), findsOneWidget);
        expect(find.text('微信'), findsOneWidget);
        expect(find.text('沪深300基金'), findsOneWidget);
        expect(find.text('招行信用卡'), findsOneWidget);

        // Minimalism guard: NO monthly delta pill inside Net Worth card
        final heroCard = find.byKey(const Key('net_worth_card'));
        expect(heroCard, findsOneWidget);
        expect(
          find.descendant(of: heroCard, matching: find.textContaining('本月')),
          findsNothing,
        );
        expect(
          find.descendant(of: heroCard, matching: find.textContaining('较上月')),
          findsNothing,
        );
        expect(
          find.descendant(of: heroCard, matching: find.textContaining('%')),
          findsNothing,
        );

        // Bottom padding >= 112px on scrollable list
        final scrollView = tester.widget<ListView>(
          find.byKey(const Key('assets_home_list')),
        );
        final resolvedPadding = scrollView.padding! as EdgeInsets;
        expect(resolvedPadding.bottom, greaterThanOrEqualTo(112));

        // Unmount before db.close()
        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Tapping eye icon toggles all home amounts to ••••••',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        expect(find.text('¥40,160.50'), findsOneWidget);
        expect(find.text(AmountText.maskedPlaceholder), findsNothing);

        await tester.tap(find.byKey(const Key('eye_toggle_button')));
        await tester.pumpAndSettle();

        expect(find.text('¥40,160.50'), findsNothing);
        expect(find.text('¥42,680.50'), findsNothing);
        expect(find.text('¥28,680.50'), findsNothing);
        expect(find.text('¥18,450.50'), findsNothing);
        expect(find.text(AmountText.maskedPlaceholder), findsAtLeastNWidgets(7));

        // Toggle back to visible
        await tester.tap(find.byKey(const Key('eye_toggle_button')));
        await tester.pumpAndSettle();

        expect(find.text('¥40,160.50'), findsOneWidget);
        expect(find.text(AmountText.maskedPlaceholder), findsNothing);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Tapping an account opens BalanceEditSheet without a trend chart, saving a new amount updates Home totals immediately and appends to recent edit logs',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        // Tap 招商银行 row
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        expect(find.byType(BalanceEditSheet), findsOneWidget);
        expect(find.byType(FrostedContainer), findsAtLeastNWidgets(1));
        // NO per-account trend chart in BalanceEditSheet
        expect(
          find.descendant(
            of: find.byType(BalanceEditSheet),
            matching: find.byType(LineChart),
          ),
          findsNothing,
        );
        expect(find.text('今天'), findsOneWidget);
        expect(find.text('编辑账户'), findsOneWidget);

        // Enter new balance and note
        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '20000.50',
        );
        await tester.enterText(
          find.byKey(const Key('balance_note_field')),
          '发工资入账',
        );
        await tester.tap(find.byKey(const Key('balance_save_button')));
        await tester.pumpAndSettle();

        // Sheet dismissed and Home totals updated (+1550.00 -> net worth 41,710.50)
        expect(find.byType(BalanceEditSheet), findsNothing);
        expect(find.text('¥41,710.50'), findsOneWidget);
        expect(find.text('¥44,230.50'), findsOneWidget);
        expect(find.text('¥30,230.50'), findsOneWidget);

        // Re-open sheet to verify edit log was appended
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        expect(find.text('发工资入账'), findsOneWidget);
        expect(find.textContaining('¥20,000.50'), findsAtLeastNWidgets(1));

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Archiving a non-zero account shows only "清零并归档" and "取消"; confirming zeroes balance and removes account from Home',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsOneWidget);

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_archive_button')),
          formScrollable,
        );

        // Dialog must show ONLY "清零并归档" and "取消"
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('清零并归档'), findsOneWidget);
        expect(find.text('取消'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextButton),
          ),
          findsNWidgets(2),
        );

        await tester.tap(find.text('清零并归档'));
        await tester.pumpAndSettle();

        // Account removed from Home and totals recalculated (-18450.50 -> 21,710.00)
        expect(find.byType(AccountFormScreen), findsNothing);
        expect(find.byType(BalanceEditSheet), findsNothing);
        expect(find.text('招商银行'), findsNothing);
        expect(find.text('¥21,710.00'), findsOneWidget);

        // Verify snapshot zeroed in DB
        final allSnapshots = await snapshotRepo.getAllSnapshots();
        final cmbAccounts = (await accountRepo.getAllAccounts())
            .where((a) => a.name == '招商银行')
            .toList();
        expect(cmbAccounts.single.isArchived, isTrue);
        final cmbZeroSnap = allSnapshots.firstWhere(
          (s) => s.accountId == cmbAccounts.single.id && s.recordDate == todayKey,
        );
        expect(cmbZeroSnap.balanceCents, 0);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Changing category on an existing account displays recalculation warning dialog before saving',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsOneWidget);

        // Change category from 流动资金 to 投资理财
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('category_selector')),
            matching: find.text('投资理财'),
          ),
        );
        await tester.pumpAndSettle();

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_save_button')),
          formScrollable,
        );

        expect(
          find.text('修改账户大类将按新分类重新计算该账户的历史结构占比与净资产，是否继续？'),
          findsOneWidget,
        );

        // Confirm category change
        await tester.tap(find.text('继续保存'));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsNothing);

        // 流动资金 drops to 微信 10,230.00; 投资理财 rises to 32,450.50
        expect(find.text('¥10,230.00'), findsNWidgets(2)); // subtotal + row
        expect(find.text('¥32,450.50'), findsOneWidget); // investment subtotal

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Adding a new account via + button uses category picker, auto-fills default name, and updates Home',
      (WidgetTester tester) async {
        await pumpShell(tester);

        expect(find.text('暂无活跃账户'), findsOneWidget);

        await tester.tap(find.byKey(const Key('add_account_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AccountCategoryPickerScreen), findsOneWidget);
        // Banks stay nested inside the bank sub-picker (no 招商银行 cluttering top grid).
        expect(find.text('招商银行'), findsNothing);

        await tester.tap(find.byKey(const Key('picker_preset_alipay')));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsOneWidget);
        // Auto-filled default name from icon selection
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('account_name_field')))
              .controller
              ?.text,
          '支付宝',
        );

        await tester.enterText(
          find.byKey(const Key('account_name_field')),
          '我的支付宝',
        );
        await tester.enterText(
          find.byKey(const Key('account_initial_balance_field')),
          '1234.56',
        );

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_save_button')),
          formScrollable,
        );

        expect(find.byType(AccountFormScreen), findsNothing);
        expect(find.text('我的支付宝'), findsOneWidget);
        expect(find.text('¥1,234.56'), findsNWidgets(4));

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Hard deleting an account shows destructive warning dialog and deletes snapshots',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        final homeScrollable = find
            .descendant(
              of: find.byKey(const Key('assets_home_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(tester, find.text('招行信用卡'), homeScrollable);
        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_delete_button')),
          formScrollable,
        );

        expect(find.text('永久删除账户'), findsOneWidget);
        expect(find.textContaining('不可恢复'), findsOneWidget);

        await tester.tap(find.text('确认删除'));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsNothing);
        expect(find.byType(BalanceEditSheet), findsNothing);
        expect(find.text('招行信用卡'), findsNothing);
        // Net worth rises by 2520.00 -> 42,680.50
        expect(find.text('¥42,680.50'), findsNWidgets(2)); // netWorth + totalAsset

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'NavigationShell switches between 资产, 图表, 我的 tabs and supports custom pages',
      (WidgetTester tester) async {
        await pumpShell(
          tester,
          home: const NavigationShell(
            analyticsPage: Scaffold(body: Center(child: Text('自定义图表页'))),
            settingsPage: Scaffold(body: Center(child: Text('自定义设置页'))),
          ),
        );

        await tester.tap(
          find.descendant(
            of: find.byType(FrostedContainer),
            matching: find.text('图表'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('自定义图表页'), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(FrostedContainer),
            matching: find.text('我的'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('自定义设置页'), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'BalanceEditSheet date picker is capped at todayKey and allows historical backfill without overwriting today',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('balance_date_chip')));
        await tester.pumpAndSettle();

        final picker = tester.widget<CalendarDatePicker>(
          find.byType(CalendarDatePicker),
        );
        expect(picker.lastDate, DateTime(2026, 12, 12));

        // Select day 10 (2026-12-10)
        await tester.tap(find.text('10'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.text('2026-12-10'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '15000.00',
        );
        await tester.tap(find.byKey(const Key('balance_save_button')));
        await tester.pumpAndSettle();

        // Today (2026-12-12) balance remains 18,450.50 on Home
        expect(find.text('¥18,450.50'), findsOneWidget);

        final snapshots = await snapshotRepo.getAllSnapshots();
        final cmb = (await accountRepo.getAllAccounts())
            .firstWhere((a) => a.name == '招商银行');
        final backfill = snapshots.firstWhere(
          (s) => s.accountId == cmb.id && s.recordDate == '2026-12-10',
        );
        final todaySnap = snapshots.firstWhere(
          (s) => s.accountId == cmb.id && s.recordDate == todayKey,
        );
        expect(backfill.balanceCents, 1500000);
        expect(todaySnap.balanceCents, 1845050);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'AssetsHomeScreen adds bottom safe-area inset to 112px list padding',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              todayKeyProvider.overrideWithValue(todayKey),
            ],
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(400, 800),
                padding: EdgeInsets.only(bottom: 34),
              ),
              child: MaterialApp(
                theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
                home: const NavigationShell(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scrollView = tester.widget<ListView>(
          find.byKey(const Key('assets_home_list')),
        );
        final resolvedPadding = scrollView.padding! as EdgeInsets;
        expect(resolvedPadding.bottom, 146);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'BalanceEditSheet and AccountFormScreen show validation errors for invalid money and empty name',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        // BalanceEditSheet invalid money (>2 decimals and negative)
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '12.345',
        );
        await tester.tap(find.byKey(const Key('balance_save_button')));
        await tester.pumpAndSettle();

        expect(find.byType(BalanceEditSheet), findsOneWidget);
        expect(find.text('请输入有效金额（非负且最多两位小数）'), findsOneWidget);

        // Navigate to AccountFormScreen via 编辑账户 and test empty name
        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('account_name_field')),
          '   ',
        );
        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_save_button')),
          formScrollable,
        );

        expect(find.byType(AccountFormScreen), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('account_name_field')),
          -200,
          scrollable: formScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('请输入账户名称'), findsOneWidget);

        // Close edit form and test invalid initial balance in create mode
        await tester.pageBack();
        await tester.pumpAndSettle();
        Navigator.of(
          tester.element(find.byType(BalanceEditSheet)),
        ).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('add_account_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('picker_preset_wechat')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('account_name_field')),
          '测试账户',
        );
        await tester.enterText(
          find.byKey(const Key('account_initial_balance_field')),
          '-50',
        );
        final createScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_save_button')),
          createScrollable,
        );

        expect(find.byType(AccountFormScreen), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('account_initial_balance_field')),
          -200,
          scrollable: createScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('请输入有效金额（非负且最多两位小数）'), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Archiving a zero-balance account shows "确认归档" and archives it cleanly',
      (WidgetTester tester) async {
        await accountRepo.createAccount(
          name: '零余额卡',
          category: AssetCategory.liquid,
          iconKey: 'bank_card',
          accentColor: 0xFF2563EB,
          initialBalanceCents: 0,
          now: DateTime(2026, 12, 12, 9, 0),
        );
        await pumpShell(tester);

        await tester.tap(find.text('零余额卡'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_archive_button')),
          formScrollable,
        );

        expect(find.text('确认归档'), findsOneWidget);
        expect(find.text('清零并归档'), findsNothing);

        await tester.tap(find.text('确认归档'));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsNothing);
        expect(find.text('零余额卡'), findsNothing);

        final accounts = await accountRepo.getAllAccounts();
        expect(accounts.single.isArchived, isTrue);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Canceling category-change warning dialog and archive dialog does not mutate DB',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        // Change category and cancel warning dialog
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('category_selector')),
            matching: find.text('投资理财'),
          ),
        );
        await tester.pumpAndSettle();

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_save_button')),
          formScrollable,
        );

        expect(
          find.text('修改账户大类将按新分类重新计算该账户的历史结构占比与净资产，是否继续？'),
          findsOneWidget,
        );
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();

        // Still on AccountFormScreen; DB category unchanged
        expect(find.byType(AccountFormScreen), findsOneWidget);
        var cmb = (await accountRepo.getAllAccounts())
            .firstWhere((a) => a.name == '招商银行');
        expect(cmb.category, AssetCategory.liquid.storageValue);

        // Open archive dialog and cancel it
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_archive_button')),
          formScrollable,
        );
        expect(find.text('清零并归档'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();

        expect(find.byType(AccountFormScreen), findsOneWidget);
        cmb = (await accountRepo.getAllAccounts())
            .firstWhere((a) => a.name == '招商银行');
        expect(cmb.isArchived, isFalse);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Tapping empty-state "添加第一个账户" CTA opens AccountCategoryPickerScreen and supports bank/credit-card sub-picker & smart autofill',
      (WidgetTester tester) async {
        await pumpShell(tester);

        expect(find.text('暂无活跃账户'), findsOneWidget);
        await tester.tap(find.text('添加第一个账户'));
        await tester.pumpAndSettle();

        expect(find.byType(AccountCategoryPickerScreen), findsOneWidget);

        // Selecting 基金 goes straight to form with auto-filled name '基金' & category '投资理财'
        final pickerScrollable = find
            .descendant(
              of: find.byKey(const Key('category_picker_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('picker_preset_fund')),
          pickerScrollable,
        );

        expect(find.byType(AccountFormScreen), findsOneWidget);
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('account_name_field')))
              .controller
              ?.text,
          '基金',
        );

        // Changing icon via picker -> 信用卡 -> 招商银行 updates auto-filled name to '招商银行信用卡'
        await tester.tap(find.byKey(const Key('change_icon_button')));
        await tester.pumpAndSettle();
        final secondPickerScrollable = find
            .descendant(
              of: find.byKey(const Key('category_picker_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('picker_preset_credit_card')),
          secondPickerScrollable,
        );
        expect(find.byKey(const Key('bank_search_field')), findsOneWidget);
        await tester.tap(find.byKey(const Key('bank_option_cmb')));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<TextField>(find.byKey(const Key('account_name_field')))
              .controller
              ?.text,
          '招商银行信用卡',
        );

        // Once user edits name manually, switching icon does NOT overwrite it
        await tester.enterText(
          find.byKey(const Key('account_name_field')),
          '我的私人卡',
        );
        await tester.tap(find.byKey(const Key('change_icon_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('picker_preset_bank_card')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('bank_option_cmb')));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<TextField>(find.byKey(const Key('account_name_field')))
              .controller
              ?.text,
          '我的私人卡',
        );

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Repository write failures show SnackBar instead of unhandled async error',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        // Close DB to force repository write failure on save
        dbClosed = true;
        await tester.runAsync(() => db.close());

        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '19000.00',
        );
        await tester.tap(find.byKey(const Key('balance_save_button')));
        await tester.pumpAndSettle();

        expect(find.byType(BalanceEditSheet), findsOneWidget);
        expect(find.textContaining('保存失败：'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 1));
      },
    );

    testWidgets(
      'Reordering accounts via modal sheet persists via AccountRepository.reorderAccounts and updates display order',
      (WidgetTester tester) async {
        await seedSamplePortfolio();
        await pumpShell(tester);

        // Initial liquid order: 招商银行 above 微信.
        expect(
          tester.getTopLeft(find.text('招商银行')).dy,
          lessThan(tester.getTopLeft(find.text('微信')).dy),
        );

        await tester.tap(find.byKey(const Key('reorder_accounts_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('account_reorder_sheet')), findsOneWidget);

        final accountsBefore = await accountRepo.getAllAccounts();
        final cmb = accountsBefore.firstWhere((a) => a.name == '招商银行');
        final wechat = accountsBefore.firstWhere((a) => a.name == '微信');
        final fund = accountsBefore.firstWhere((a) => a.name == '沪深300基金');
        final card = accountsBefore.firstWhere((a) => a.name == '招行信用卡');

        // Drag 招商银行 below 微信 inside the liquid category list.
        final handleFinder = find.byKey(Key('reorder_handle_${cmb.id}'));
        await tester.timedDrag(
          handleFinder,
          const Offset(0, 75),
          const Duration(milliseconds: 300),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('reorder_done_button')));
        await tester.pumpAndSettle();

        // Display order on AssetsHomeScreen is updated: 微信 now appears above 招商银行.
        expect(
          tester.getTopLeft(find.text('微信')).dy,
          lessThan(tester.getTopLeft(find.text('招商银行')).dy),
        );

        // Persisted sortOrder in DB reflects [微信, 招商银行, 沪深300基金, 招行信用卡].
        final accountsAfter = await accountRepo.getAllAccounts();
        expect(
          accountsAfter.map((a) => a.id).toList(),
          [wechat.id, cmb.id, fund.id, card.id],
        );

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Toggling includeInTotal off shows 不计入 badge on Home and excludes account from Net Worth and category subtotal',
      (WidgetTester tester) async {
        final cmbId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 100000,
          initialDateKey: todayKey,
        );
        final hiddenId = await accountRepo.createAccount(
          name: '外借备用金',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF007AFF,
          initialBalanceCents: 500000,
          initialDateKey: todayKey,
        );
        expect(cmbId, isNotEmpty);

        await pumpShell(tester);
        await tester.tap(find.text('外借备用金'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('edit_account_button')));
        await tester.pumpAndSettle();

        final formScrollable = find
            .descendant(
              of: find.byKey(const Key('account_form_list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await scrollAndTap(
          tester,
          find.byKey(const Key('include_in_total_switch')),
          formScrollable,
        );
        await scrollAndTap(
          tester,
          find.byKey(const Key('account_save_button')),
          formScrollable,
        );

        expect(find.byType(AccountFormScreen), findsNothing);
        // Close BalanceEditSheet back to Home if still open
        if (find.byType(BalanceEditSheet).evaluate().isNotEmpty) {
          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();
        }

        expect(find.text('外借备用金'), findsOneWidget);
        expect(find.byKey(Key('excluded_badge_$hiddenId')), findsOneWidget);
        expect(find.text('不计入'), findsOneWidget);
        // Net worth & liquid subtotal only include 招商银行 (¥1,000.00), excluding ¥5,000.00
        expect(find.text('¥1,000.00'), findsAtLeastNWidgets(2));
        expect(find.text('¥6,000.00'), findsNothing);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'BalanceEditSheet masks balances/logs in privacy mode and refreshes carried-forward balance on historical date switch',
      (WidgetTester tester) async {
        final cmbId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 1000000, // 10,000.00 on Dec 8
          initialDateKey: '2026-12-08',
          now: DateTime(2026, 12, 8, 9),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cmbId,
          recordDate: todayKey,
          balanceCents: 1845050, // 18,450.50 on Dec 12
          now: DateTime(2026, 12, 12, 9),
        );

        await pumpShell(tester);

        // 1. Opening BalanceEditSheet focuses & selects all amount text for direct overwrite,
        //    and switching date via picker while untouched refreshes field to Dec 10 carried balance (10000.00)
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();
        final initialField = tester.widget<TextField>(
          find.byKey(const Key('balance_amount_field')),
        );
        expect(initialField.controller?.text, '18450.50');
        expect(initialField.focusNode?.hasFocus, isTrue);
        expect(
          initialField.controller?.selection,
          const TextSelection(baseOffset: 0, extentOffset: 8),
        );

        await tester.tap(find.byKey(const Key('balance_date_chip')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('10'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        final refreshedField = tester.widget<TextField>(
          find.byKey(const Key('balance_amount_field')),
        );
        expect(refreshedField.controller?.text, '10000.00');
        expect(
          refreshedField.controller?.selection,
          const TextSelection(baseOffset: 0, extentOffset: 8),
        );

        // Close sheet
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        // 2. Toggle eye mask ON -> reopening BalanceEditSheet hides current balance & edit logs
        await tester.tap(find.byKey(const Key('eye_toggle_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        expect(find.text('¥18,450.50'), findsNothing);
        expect(
          find.textContaining('当前 ${AmountText.maskedPlaceholder}'),
          findsOneWidget,
        );
        expect(find.text(AmountText.maskedPlaceholder), findsAtLeastNWidgets(2));
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('balance_amount_field')))
              .obscureText,
          isTrue,
        );

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'BalanceEditSheet supports deleting/undoing edit logs with inline undo banner and disables older same-day logs',
      (WidgetTester tester) async {
        final wxId = await accountRepo.createAccount(
          name: '微信',
          category: AssetCategory.liquid,
          iconKey: 'wechat',
          accentColor: 0xFF07C160,
          initialBalanceCents: 10000,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 9),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: wxId,
          recordDate: todayKey,
          balanceCents: 24300,
          now: DateTime(2026, 12, 12, 9),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: wxId,
          recordDate: todayKey,
          balanceCents: 243000,
          now: DateTime(2026, 12, 12, 10),
        );

        final logs = (await tester.runAsync(
          () => snapshotRepo.watchEditLogs(wxId).first,
        ))!;
        final latestLog = logs[0];
        final olderSameDayLog = logs[1];

        await pumpShell(tester);
        await tester.tap(find.text('微信'));
        await tester.pumpAndSettle();

        // Older same-day button is disabled; latest button is enabled.
        expect(
          tester
              .widget<IconButton>(
                find.byKey(Key('delete_edit_log_${olderSameDayLog.id}')),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<IconButton>(
                find.byKey(Key('delete_edit_log_${latestLog.id}')),
              )
              .onPressed,
          isNotNull,
        );

        // Undo latest same-day edit via confirmation dialog.
        await tester.tap(find.byKey(Key('delete_edit_log_${latestLog.id}')));
        await tester.pumpAndSettle();
        expect(find.text('撤销此次修改？'), findsOneWidget);
        await tester.tap(find.byKey(const Key('confirm_delete_edit_log_button')));
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        // Inline undo banner appears and balance rolls back to ¥243.00.
        expect(find.byKey(const Key('deleted_log_undo_banner')), findsOneWidget);
        final currentTexts = tester
            .widgetList<Text>(find.textContaining('当前'))
            .map((t) => t.data)
            .toList();
        expect(currentTexts, anyElement(contains('当前 ¥243.00')));

        // 1-tap Undo restores ¥2,430.00.
        await tester.tap(find.byKey(const Key('undo_deleted_log_button')));
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('deleted_log_undo_banner')), findsNothing);
        expect(find.textContaining('当前 ¥2,430.00'), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'BalanceEditSheet single-log delete masks dialog under privacy mode, refreshes input when deleting earlier carried-forward date, and uses full-DB preview past 30-log cap',
      (WidgetTester tester) async {
        final accId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 100000, // 1,000.00 on Dec 8
          initialDateKey: '2026-12-08',
          now: DateTime(2026, 12, 8, 9),
        );
        // Dec 10 has 2 edits (1500.00 then 2000.00); Dec 12 carries forward 2000.00.
        await snapshotRepo.upsertDailyBalance(
          accountId: accId,
          recordDate: '2026-12-10',
          balanceCents: 150000,
          now: DateTime(2026, 12, 10, 8),
        );
        // Insert 30 intervening edits on Dec 9 so Dec 10's earlier log falls past watchEditLogs(limit: 30)
        // when we add the newer Dec 10 edit below.
        for (var i = 0; i < 30; i++) {
          await snapshotRepo.upsertDailyBalance(
            accountId: accId,
            recordDate: '2026-12-09',
            balanceCents: 110000 + i * 100,
            now: DateTime(2026, 12, 10, 9, 0, i),
          );
        }
        await snapshotRepo.upsertDailyBalance(
          accountId: accId,
          recordDate: '2026-12-10',
          balanceCents: 200000,
          now: DateTime(2026, 12, 10, 10),
        );

        final allLogs = (await tester.runAsync(
          () => snapshotRepo.watchEditLogs(accId, limit: 100).first,
        ))!;
        final latestDec10Log =
            allLogs.firstWhere((l) => l.recordDate == '2026-12-10');

        await pumpShell(tester);
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        // Even though Dec 10's older edit was pushed past limit: 30, full-DB preview
        // correctly shows "撤销此次修改？" and rolls back to ¥1,500.00.
        await tester
            .tap(find.byKey(Key('delete_edit_log_${latestDec10Log.id}')));
        await tester.pumpAndSettle();
        expect(find.text('撤销此次修改？'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.textContaining('¥1,500.00'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('confirm_delete_edit_log_button')));
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        // Input box (still on today 2026-12-12) refreshed from 2000.00 to carried-forward 1500.00!
        final refreshedField = tester.widget<TextField>(
          find.byKey(const Key('balance_amount_field')),
        );
        expect(refreshedField.controller?.text, '1500.00');

        // Close sheet, enable privacy mode, reopen, verify single-log dialog masks amount.
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('eye_toggle_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        final logsAfterUndo = (await tester.runAsync(
          () => snapshotRepo.watchEditLogs(accId, limit: 100).first,
        ))!;
        final latestDec09Log =
            logsAfterUndo.firstWhere((l) => l.recordDate == '2026-12-09');
        await tester
            .tap(find.byKey(Key('delete_edit_log_${latestDec09Log.id}')));
        await tester.pumpAndSettle();
        expect(find.textContaining(AmountText.maskedPlaceholder), findsWidgets);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'BalanceEditSheet offers optional quick non-expense exclusion on included liquid accounts with balance delta and saves both snapshot and dated exclusion',
      (WidgetTester tester) async {
        final cmbId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 500000, // 5,000.00 on Dec 11
          initialDateKey: '2026-12-11',
          now: DateTime(2026, 12, 11, 9),
        );
        await accountRepo.createAccount(
          name: '指数基金',
          category: AssetCategory.investment,
          iconKey: 'fund',
          accentColor: 0xFFF59E0B,
          initialBalanceCents: 200000,
          initialDateKey: '2026-12-11',
          now: DateTime(2026, 12, 11, 9),
        );
        expect(cmbId, isNotEmpty);

        await pumpShell(tester);

        // Investment account must NOT show exclusion toggle even when balance changes.
        await tester.tap(find.text('指数基金'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '2500',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('balance_exclusion_toggle')), findsNothing);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        // Included liquid account: unchanged amount hides toggle; changing 5,000 -> 14,800 reveals toggle.
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('balance_exclusion_toggle')), findsNothing);

        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '14800',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('balance_exclusion_toggle')), findsOneWidget);

        // Toggle ON -> pre-fills delta abs (9800.00) and defaults to 工资; user overrides to 10000 (spent 200 today!).
        await tester.tap(find.byKey(const Key('balance_exclusion_toggle')));
        await tester.pumpAndSettle();
        final exclField = tester.widget<TextField>(
          find.byKey(const Key('balance_exclusion_amount_field')),
        );
        expect(exclField.controller?.text, '9800.00');
        await tester.enterText(
          find.byKey(const Key('balance_exclusion_amount_field')),
          '10000',
        );
        await tester.enterText(
          find.byKey(const Key('balance_note_field')),
          '实发工资',
        );
        await tester.tap(find.byKey(const Key('balance_save_button')));
        await tester.pumpAndSettle();

        final adjs = await tester.runAsync(
          () => PayCycleRepository(db).getAllAdjustments(),
        );
        expect(adjs, hasLength(1));
        expect(adjs!.single.recordDate, todayKey);
        expect(adjs.single.cycleKey, isNull);
        expect(adjs.single.type, AdjustmentType.salary.storageValue);
        expect(adjs.single.amountCents, 1000000);
        expect(adjs.single.label, '实发工资');

        // Returning balance back to baseline resets exclusion toggle cleanly,
        // and deleting the edit log warns about same-day exclusion with optional delete & undo.
        await tester.tap(find.text('招商银行'));
        await tester.pumpAndSettle();

        // Enter delta, toggle ON, then restore amount back to 14800 -> hides & resets toggle.
        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '15000',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('balance_exclusion_toggle')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Switch>(find.byKey(const Key('balance_exclusion_toggle')))
              .value,
          isTrue,
        );
        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '14800',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('balance_exclusion_toggle')), findsNothing);
        // Edit away again -> toggle must stay OFF (not silently resurrected).
        await tester.enterText(
          find.byKey(const Key('balance_amount_field')),
          '15000',
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Switch>(find.byKey(const Key('balance_exclusion_toggle')))
              .value,
          isFalse,
        );

        // Toggle ON for 15000 vs 14800 (+200), then switch date to Dec 11 (baseline 5000 -> delta +10000):
        // exclusion amount must automatically refresh from 200.00 to 10000.00!
        await tester.tap(find.byKey(const Key('balance_exclusion_toggle')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(
                find.byKey(const Key('balance_exclusion_amount_field')),
              )
              .controller
              ?.text,
          '200.00',
        );
        await tester.tap(find.byKey(const Key('balance_date_chip')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('11'));
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(
                find.byKey(const Key('balance_exclusion_amount_field')),
              )
              .controller
              ?.text,
          '10000.00',
        );
        // Switch date back to today (12) for the edit-log deletion test below.
        await tester.tap(find.byKey(const Key('balance_date_chip')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('12'));
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Delete today's edit log -> dialog surfaces the 1 same-day exclusion with checkbox.
        final logs = (await tester.runAsync(
          () => snapshotRepo.watchEditLogs(cmbId, limit: 10).first,
        ))!;
        final todayLog = logs.firstWhere((l) => l.recordDate == todayKey);
        final deleteBtn = find.byKey(Key('delete_edit_log_${todayLog.id}'));
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('delete_same_day_adjustments_checkbox')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('delete_same_day_adjustments_checkbox')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_delete_edit_log_button')),
        );
        await tester.pumpAndSettle();

        final adjsAfterDelete = await tester.runAsync(
          () => PayCycleRepository(db).getAllAdjustments(),
        );
        expect(adjsAfterDelete, isEmpty);

        // Tapping inline Undo restores BOTH the snapshot/log AND the deleted adjustment atomically!
        final undoBtn = find.byKey(const Key('undo_deleted_log_button'));
        await tester.ensureVisible(undoBtn);
        await tester.pumpAndSettle();
        await tester.tap(undoBtn);
        await tester.pumpAndSettle();

        final adjsAfterUndo = await tester.runAsync(
          () => PayCycleRepository(db).getAllAdjustments(),
        );
        expect(adjsAfterUndo, hasLength(1));
        expect(adjsAfterUndo!.single.amountCents, 1000000);

        await cleanupTreeAndDb(tester);
      },
    );
  });
}
