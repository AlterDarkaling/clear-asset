import 'package:clear_asset/app/navigation_shell.dart';
import 'package:clear_asset/core/theme/app_theme.dart';
import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:clear_asset/features/analytics/analytics_screen.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const todayKey = '2026-12-12';
  late AppDatabase db;
  late AccountRepository accountRepo;
  late SnapshotRepository snapshotRepo;
  late PayCycleRepository payCycleRepo;
  bool dbClosed = false;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    dbClosed = false;
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    snapshotRepo = SnapshotRepository(db);
    payCycleRepo = PayCycleRepository(db);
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

  Future<void> pumpAnalytics(
    WidgetTester tester, {
    bool masked = false,
    GainLossColorScheme colorScheme = GainLossColorScheme.greenUpRedDown,
    bool insideShell = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayKeyProvider.overrideWithValue(todayKey),
          if (masked)
            amountMaskedProvider.overrideWith(_AlwaysMaskedNotifier.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light(colorScheme),
          home: insideShell
              ? const NavigationShell(
                  initialIndex: 1,
                  analyticsPage: AnalyticsScreen(),
                )
              : const AnalyticsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollUntilFound(
    WidgetTester tester,
    Finder target,
    Finder listFinder,
  ) async {
    final scrollable = find
        .descendant(
          of: listFinder,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(target, 250, scrollable: scrollable);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> seedMultiMonthPortfolio() async {
    final now = DateTime(2026, 12, 12, 10, 0);
    final cmbId = await accountRepo.createAccount(
      name: '招商银行',
      category: AssetCategory.liquid,
      iconKey: 'cmb',
      accentColor: 0xFFE60012,
      initialBalanceCents: 1000000, // 10,000.00
      initialDateKey: '2026-11-30',
      now: now,
    );
    final fundId = await accountRepo.createAccount(
      name: '沪深300基金',
      category: AssetCategory.investment,
      iconKey: 'fund',
      accentColor: 0xFF7C3AED,
      initialBalanceCents: 500000, // 5,000.00
      initialDateKey: '2026-11-30',
      now: now.add(const Duration(minutes: 1)),
    );
    final cardId = await accountRepo.createAccount(
      name: '招行信用卡',
      category: AssetCategory.liability,
      iconKey: 'credit_card',
      accentColor: 0xFFE11D48,
      initialBalanceCents: 200000, // 2,000.00
      initialDateKey: '2026-11-30',
      now: now.add(const Duration(minutes: 2)),
    );

    // Dec 5 trough: liquid drops to 9,000.00, card grows to 3,000.00 -> NW = 11,000.00
    await snapshotRepo.upsertDailyBalance(
      accountId: cmbId,
      recordDate: '2026-12-05',
      balanceCents: 900000,
      now: now.add(const Duration(minutes: 3)),
    );
    await snapshotRepo.upsertDailyBalance(
      accountId: cardId,
      recordDate: '2026-12-05',
      balanceCents: 300000,
      now: now.add(const Duration(minutes: 4)),
    );

    // Dec 10 peak: liquid rises to 18,000.00, fund rises to 5,500.00, card = 3,000.00 -> NW = 20,500.00
    await snapshotRepo.upsertDailyBalance(
      accountId: cmbId,
      recordDate: '2026-12-10',
      balanceCents: 1800000,
      now: now.add(const Duration(minutes: 5)),
    );
    await snapshotRepo.upsertDailyBalance(
      accountId: fundId,
      recordDate: '2026-12-10',
      balanceCents: 550000,
      now: now.add(const Duration(minutes: 6)),
    );

    // Dec 12 end: liquid = 14,000.00, fund = 5,500.00, card = 2,500.00 -> NW = 17,000.00
    await snapshotRepo.upsertDailyBalance(
      accountId: cmbId,
      recordDate: '2026-12-12',
      balanceCents: 1400000,
      now: now.add(const Duration(minutes: 7)),
    );
    await snapshotRepo.upsertDailyBalance(
      accountId: cardId,
      recordDate: '2026-12-12',
      balanceCents: 250000,
      now: now.add(const Duration(minutes: 8)),
    );
  }

  group('AnalyticsScreen segmented navigation & bottom clearance', () {
    testWidgets(
      'AnalyticsScreen switches cleanly across 走势与结构, 总结, and 消费推算',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester, insideShell: true);

        expect(
          find.byType(CupertinoSlidingSegmentedControl<int>),
          findsOneWidget,
        );
        expect(find.text('走势与结构'), findsOneWidget);
        expect(find.text('总结'), findsOneWidget);
        expect(find.text('消费推算'), findsOneWidget);

        // Default tab: TrendStructureTab
        expect(find.byKey(const Key('trend_structure_list')), findsOneWidget);
        final trendList = tester.widget<ListView>(
          find.byKey(const Key('trend_structure_list')),
        );
        expect(
          (trendList.padding! as EdgeInsets).bottom,
          greaterThanOrEqualTo(112),
        );

        // Switch to 总结
        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('monthly_summary_list')), findsOneWidget);
        expect(find.text('2026年12月'), findsOneWidget);

        // Switch to 消费推算
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('payday_expense_list')), findsOneWidget);
        expect(find.text('启用发薪周期推算'), findsOneWidget);

        // Switch back to 走势与结构
        await tester.tap(find.text('走势与结构'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('trend_structure_list')), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );
  });

  group('TrendStructureTab safety & charts', () {
    testWidgets(
      'TrendStructureTab handles empty state, single-day user state, and negative net worth without layout/chart exceptions',
      (WidgetTester tester) async {
        // 1. Empty state (0 accounts, 0 snapshots)
        await pumpAnalytics(tester);
        expect(find.byKey(const Key('trend_chart_card')), findsOneWidget);
        expect(find.textContaining('暂无'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        // 2. Single-day user state with flat values
        final now = DateTime(2026, 12, 12, 9, 0);
        final cashId = await accountRepo.createAccount(
          name: '现金',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF10B981,
          initialBalanceCents: 0,
          initialDateKey: todayKey,
          now: now,
        );
        await tester.pumpAndSettle();
        expect(find.byType(LineChart), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. Negative net worth state (0 assets + liability -> >100% debt ratio)
        await accountRepo.createAccount(
          name: '消费贷',
          category: AssetCategory.liability,
          iconKey: 'debt',
          accentColor: 0xFFF43F5E,
          initialBalanceCents: 500000,
          initialDateKey: todayKey,
          now: now.add(const Duration(minutes: 1)),
        );
        // Archive zero-balance liquid account so assets = 0, liability = 5000
        await accountRepo.archiveAccountWithZero(
          cashId,
          archiveDateKey: todayKey,
          now: now,
        );
        await tester.pumpAndSettle();

        expect(find.byType(LineChart), findsOneWidget);
        // Switch metric to 负债 and verify liability pie & ranking render
        await tester.tap(find.text('负债').first);
        await tester.pumpAndSettle();
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.text('消费贷'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'TrendStructureTab renders LineChart, PieChart, BarChart, account ranking, and masks all amounts when amountMaskedProvider is true',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester, masked: false);

        expect(find.byType(LineChart), findsOneWidget);
        expect(find.byType(PieChart), findsOneWidget);

        // Scroll to stacked BarChart and Account Ranking
        final listFinder = find.byKey(const Key('trend_structure_list'));
        await scrollUntilFound(
          tester,
          find.byKey(const Key('monthly_stacked_chart_card')),
          listFinder,
        );
        expect(find.byType(BarChart), findsOneWidget);

        await scrollUntilFound(
          tester,
          find.byKey(const Key('account_ranking_card')),
          listFinder,
        );
        expect(find.text('招商银行'), findsAtLeastNWidgets(1));
        expect(find.text('沪深300基金'), findsAtLeastNWidgets(1));

        // Toggle privacy mask via eye button and verify no amounts leak
        await tester.tap(find.byKey(const Key('analytics_eye_toggle_button')));
        await tester.pumpAndSettle();
        expect(find.text(AmountText.maskedPlaceholder), findsAtLeastNWidgets(3));
        expect(find.text('¥14,000.00'), findsNothing);
        expect(find.text('¥19,500.00'), findsNothing);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'TrendStructureTab shows FrostedContainer tooltip on LineChart touch',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester);

        final lineChartFinder = find.byType(LineChart);
        expect(lineChartFinder, findsOneWidget);

        final chartCenter = tester.getCenter(lineChartFinder);
        await tester.tapAt(chartCenter);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('trend_chart_card')),
            matching: find.byType(FrostedContainer),
          ),
          findsOneWidget,
        );

        await cleanupTreeAndDb(tester);
      },
    );
  });

  group('MonthlySummaryTab', () {
    testWidgets(
      'MonthlySummaryTab displays net change, peak/trough dates, and account delta ranking respecting SemanticColors',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(
          tester,
          colorScheme: GainLossColorScheme.greenUpRedDown,
        );

        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();

        // Next month button disabled on current month (2026年12月)
        final nextBtn = tester.widget<IconButton>(
          find.byKey(const Key('next_month_button')),
        );
        expect(nextBtn.onPressed, isNull);

        // Baseline Nov 30 NW = 10,000 + 5,000 - 2,000 = 13,000.00
        // End Dec 12 NW = 14,000 + 5,500 - 2,500 = 17,000.00 -> net change = +4,000.00
        expect(find.text('¥17,000.00'), findsOneWidget);
        final heroNetChange = find.descendant(
          of: find.byKey(const Key('monthly_summary_hero_card')),
          matching: find.text('+¥4,000.00'),
        );
        expect(heroNetChange, findsOneWidget);

        // Peak Dec 10 = 20,500.00, Trough Dec 5 = 11,000.00
        expect(find.text('¥20,500.00'), findsOneWidget);
        expect(find.textContaining('2026-12-10'), findsOneWidget);
        expect(find.text('¥11,000.00'), findsOneWidget);
        expect(find.textContaining('2026-12-05'), findsOneWidget);

        // Verify positive SemanticColors color on +¥4,000.00
        final context = tester.element(heroNetChange);
        final semantic = SemanticColors.of(context);
        final deltaText = tester.widget<Text>(heroNetChange);
        expect(deltaText.style?.color, semantic.positive);

        // Account delta ranking: 招商银行 +4,000.00, 沪深300基金 +500.00, 招行信用卡 +500.00
        final listFinder = find.byKey(const Key('monthly_summary_list'));
        await scrollUntilFound(
          tester,
          find.byKey(const Key('monthly_account_delta_card')),
          listFinder,
        );
        expect(find.text('招商银行'), findsOneWidget);
        expect(find.text('沪深300基金'), findsOneWidget);
        expect(find.text('招行信用卡'), findsOneWidget);

        // Navigate to previous month (2026年11月) and verify next button enables
        final scrollable = find.descendant(
          of: listFinder,
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('prev_month_button')),
          -250,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('prev_month_button')));
        await tester.pumpAndSettle();
        expect(find.text('2026年11月'), findsOneWidget);

        final enabledNext = tester.widget<IconButton>(
          find.byKey(const Key('next_month_button')),
        );
        expect(enabledNext.onPressed, isNotNull);

        await cleanupTreeAndDb(tester);
      },
    );
  });

  group('PaydayExpenseTab', () {
    testWidgets(
      'PaydayExpenseTab shows onboarding without salary; after enabling payday, shows dated income-exclusion spending, linked 距上次记账, negative-warning quick exclusion, auto savings rate, and 4-type exclusion sheet',
      (WidgetTester tester) async {
        // Pre-cycle Dec 9 = 10,000; Dec 10 payday -> 16,000; Dec 12 -> 14,000
        // (with 8,000 salary logged on Dec 10, real spending = 10,000 + 8,000 - 14,000 = 4,000).
        final now = DateTime(2026, 12, 12, 10, 0);
        final cmbId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 1000000, // 10,000.00 on Dec 9
          initialDateKey: '2026-12-09',
          now: now,
        );
        await accountRepo.createAccount(
          name: '指数基金',
          category: AssetCategory.investment,
          iconKey: 'fund',
          accentColor: 0xFFF59E0B,
          initialBalanceCents: 500000,
          initialDateKey: '2026-12-09',
          now: now,
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cmbId,
          recordDate: '2026-12-10',
          balanceCents: 1600000, // 16,000.00 on Dec 10
          now: now.add(const Duration(minutes: 1)),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cmbId,
          recordDate: '2026-12-12',
          balanceCents: 1400000, // 14,000.00 on Dec 12
          now: now.add(const Duration(minutes: 2)),
        );

        await pumpAnalytics(tester);
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        // Unconfigured onboarding shown without default_salary_field
        expect(find.byKey(const Key('payday_onboarding_card')), findsOneWidget);
        expect(find.byKey(const Key('default_salary_field')), findsNothing);
        expect(find.text('启用发薪周期推算'), findsOneWidget);

        // Pick payday 10 & enable
        await tester.tap(find.byKey(const Key('payday_day_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('每月 10 日').last);
        await tester.pumpAndSettle();

        final enableBtn = find.text('启用发薪周期推算');
        await scrollUntilFound(
          tester,
          enableBtn,
          find.byKey(const Key('payday_expense_list')),
        );
        await tester.tap(enableBtn);
        await tester.pumpAndSettle();

        // No redundant standalone top 账面变化 card once payday is enabled; linked 距上次记账 lives inside hero card!
        expect(find.byKey(const Key('recent_balance_changes_card')), findsNothing);
        final heroCard = find.byKey(const Key('payday_spending_hero_card'));
        expect(heroCard, findsOneWidget);
        expect(
          find.descendant(
            of: heroCard,
            matching: find.byKey(const Key('recent_change_since_last')),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('12.10'), findsOneWidget);
        expect(find.textContaining('进行中'), findsOneWidget);
        expect(find.text('本期真实支出'), findsOneWidget);
        expect(find.text('期初余额 + 排除入账 − 当前余额 = 真实支出'), findsOneWidget);

        // Before excluding salary: 10,000 + 0 - 14,000 = -4,000 -> negative warning + quick exclusion CTA!
        expect(find.byKey(const Key('negative_spending_banner')), findsOneWidget);
        expect(
          find.descendant(of: heroCard, matching: find.text('-¥4,000.00')),
          findsAtLeastNWidgets(1),
        );
        expect(find.byKey(const Key('savings_rate_badge')), findsNothing);

        // Tap '去补登排除' -> defaults to 工资; enter 8000 & save -> spending becomes ¥4,000.00 & savings rate 50.0%
        await tester.tap(find.byKey(const Key('quick_add_exclusion_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('adjustment_date_chip')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('adjustment_amount_field')),
          '8000',
        );
        await tester.tap(find.text('保存记录'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('negative_spending_banner')), findsNothing);
        expect(find.byKey(const Key('savings_rate_badge')), findsOneWidget);
        expect(find.text('储蓄率 50.0%'), findsOneWidget);
        expect(
          find.descendant(of: heroCard, matching: find.text('¥4,000.00')),
          findsAtLeastNWidgets(1),
        );

        // Verify config persisted without defaultSalaryCents
        final savedConfig = await payCycleRepo.getConfig();
        expect(savedConfig.paydayEnabled, isTrue);
        expect(savedConfig.paydayDay, 10);
        expect(savedConfig.defaultSalaryCents, isNull);

        // Add toInvestment 1000 via '+ 登记排除' (all 4 chips present) -> spending drops to ¥3,000.00
        final listFinder = find.byKey(const Key('payday_expense_list'));
        await scrollUntilFound(
          tester,
          find.byKey(const Key('add_adjustment_button')),
          listFinder,
        );
        await tester.tap(find.byKey(const Key('add_adjustment_button')));
        await tester.pumpAndSettle();

        expect(find.text('登记非消费排除'), findsOneWidget);
        for (final label in ['工资', '其他收入', '转入投资', '投资赎回']) {
          expect(
            find.descendant(
              of: find.byType(BottomSheet),
              matching: find.text(label),
            ),
            findsOneWidget,
          );
        }
        await tester.tap(find.text('转入投资'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('adjustment_amount_field')),
          '1000',
        );
        await tester.tap(find.text('保存记录'));
        await tester.pumpAndSettle();

        final listScrollable = find
            .descendant(
              of: listFinder,
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('payday_spending_hero_card')),
          -250,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('¥3,000.00'), findsAtLeastNWidgets(1));

        // Scroll to 6-cycle comparison BarChart
        await scrollUntilFound(
          tester,
          find.byKey(const Key('payday_cycles_chart_card')),
          listFinder,
        );
        expect(find.byType(BarChart), findsOneWidget);

        // Delete newest exclusion (转入投资 1000) -> spending returns to ¥4,000.00
        await tester.scrollUntilVisible(
          find.byIcon(Icons.delete_outline_rounded).first,
          -250,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('payday_spending_hero_card')),
          -250,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('¥4,000.00'), findsAtLeastNWidgets(1));

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'MonthlySummaryTab renders >100% debt ratio on negative net worth and masks amounts in MonthlySummaryTab and PaydayExpenseTab',
      (WidgetTester tester) async {
        final now = DateTime(2026, 12, 12, 10, 0);
        final loanId = await accountRepo.createAccount(
          name: '消费贷',
          category: AssetCategory.liability,
          iconKey: 'debt',
          accentColor: 0xFFF43F5E,
          initialBalanceCents: 500000,
          initialDateKey: '2026-12-01',
          now: now,
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: loanId,
          recordDate: '2026-12-10',
          balanceCents: 500000,
          now: now,
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: loanId,
          recordDate: '2026-12-12',
          balanceCents: 500000,
          now: now,
        );
        await payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: true,
            paydayDay: 10,
            shiftWeekendToFriday: true,
            defaultSalaryCents: 800000,
          ),
        );

        await pumpAnalytics(tester, masked: true);

        // MonthlySummaryTab masked + >100% debt ratio
        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();
        expect(find.text('>100%'), findsOneWidget);
        expect(find.text(AmountText.maskedPlaceholder), findsAtLeastNWidgets(3));
        expect(find.text('¥5,000.00'), findsNothing);

        // PaydayExpenseTab masked + cycle navigation < / >
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();
        expect(find.text(AmountText.maskedPlaceholder), findsAtLeastNWidgets(4));
        expect(find.text('¥8,000.00'), findsNothing);

        final nextBtn = tester.widget<IconButton>(
          find.byKey(const Key('next_cycle_button')),
        );
        expect(nextBtn.onPressed, isNull);

        await tester.tap(find.byKey(const Key('prev_cycle_button')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<IconButton>(find.byKey(const Key('next_cycle_button')))
              .onPressed,
          isNotNull,
        );

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'TrendStructureTab switches metrics (总资产) and time ranges (按月, 按年, 全部) without errors',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester);

        await tester.tap(find.text('总资产').first);
        await tester.pumpAndSettle();
        expect(find.byType(LineChart), findsOneWidget);
        expect(find.text('¥19,500.00'), findsAtLeastNWidgets(1));

        for (final label in ['7天', '按月', '按年', '全部']) {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(find.byType(LineChart), findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'MonthlySummaryTab respects GainLossColorScheme.redUpGreenDown and inverts liability delta color',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(
          tester,
          colorScheme: GainLossColorScheme.redUpGreenDown,
        );

        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();

        final listFinder = find.byKey(const Key('monthly_summary_list'));
        await scrollUntilFound(
          tester,
          find.byKey(const Key('monthly_account_delta_card')),
          listFinder,
        );

        final deltaCard = find.byKey(const Key('monthly_account_delta_card'));
        final assetDeltaFinder = find.descendant(
          of: deltaCard,
          matching: find.text('+¥4,000.00'),
        );
        // 招行信用卡 increased from 2,000 to 2,500 (+¥500.00) while 沪深300基金 also gained +¥500.00;
        // both appear in the delta card (fund first or liability second). Find both +¥500.00 texts.
        final plus500Finder = find.descendant(
          of: deltaCard,
          matching: find.text('+¥500.00'),
        );
        expect(assetDeltaFinder, findsOneWidget);
        expect(plus500Finder, findsNWidgets(2));

        final element = tester.element(deltaCard);
        final semantic = SemanticColors.of(element);
        // In redUpGreenDown: positive == red, negative == green.
        final assetDeltaText = tester.widget<Text>(assetDeltaFinder);
        expect(assetDeltaText.style?.color, semantic.positive);

        final colors500 = tester
            .widgetList<Text>(plus500Finder)
            .map((t) => t.style?.color)
            .toList();
        expect(colors500, containsAll([semantic.positive, semantic.negative]));

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'PaydayExpenseTab supports edit_cycle_start_button override and stale selectedCycleKey fallback',
      (WidgetTester tester) async {
        final now = DateTime(2026, 12, 12, 10, 0);
        await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 1000000,
          initialDateKey: '2026-12-01',
          now: now,
        );

        await payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: false,
            paydayDay: 10,
            defaultSalaryCents: 1500050,
          ),
        );
        await pumpAnalytics(tester);
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('default_salary_field')), findsNothing);

        // Enable payday and verify configured view renders (without legacy defaultSalaryCents).
        final enableBtn = find.text('启用发薪周期推算');
        await scrollUntilFound(
          tester,
          enableBtn,
          find.byKey(const Key('payday_expense_list')),
        );
        await tester.tap(enableBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('edit_cycle_start_button')), findsOneWidget);
        expect(
          (await payCycleRepo.getConfig()).defaultSalaryCents,
          isNull,
        );

        // 2. Test edit_cycle_start_button -> showDatePicker -> overrideCycleStartDate to 2026-12-08.
        await tester.tap(find.byKey(const Key('edit_cycle_start_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('8'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.textContaining('12.08'), findsOneWidget);
        final updatedCycle = await payCycleRepo.getCycle('2026-12');
        expect(updatedCycle?.startDate, '2026-12-08');
        expect(updatedCycle?.isManualOverride, isTrue);

        // 3. Set a stale non-existent selectedCycleKeyProvider and verify no infinite spinner.
        final container = ProviderScope.containerOf(
          tester.element(find.byKey(const Key('payday_expense_list'))),
        );
        container.read(selectedCycleKeyProvider.notifier).select('2020-01');
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byKey(const Key('payday_spending_hero_card')), findsOneWidget);
        expect(container.read(selectedCycleKeyProvider), isNull);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'PaydayExpenseTab renders baselineOnly, first-cycle fallback hint, and clears hint once pre-cycle snapshot exists (360x780 @ 1.3x)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final now = DateTime(2026, 12, 12, 10, 0);
        final cashId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 1000000,
          initialDateKey: '2026-12-11',
          now: now,
        );
        await payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: true,
            paydayDay: 10,
            shiftWeekendToFriday: true,
          ),
        );

        await pumpAnalytics(tester);
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        // First-ever single snapshot inside cycle -> baselineOnly banner
        expect(find.byKey(const Key('cycle_baseline_only_banner')), findsOneWidget);
        expect(find.textContaining('2026-12-11'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Second snapshot on 2026-12-12 -> ready with first_cycle_fallback_banner
        await tester.runAsync(() async {
          await snapshotRepo.upsertDailyBalance(
            accountId: cashId,
            recordDate: '2026-12-12',
            balanceCents: 900000,
            now: now,
          );
        });
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('first_cycle_fallback_banner')), findsOneWidget);
        expect(find.text('首期以首个记账日 2026-12-11 为期初基准'), findsOneWidget);
        expect(find.text('¥1,000.00'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        // Once a pre-cycle snapshot exists on 2026-12-09 (11,000), fallback hint disappears and spending = 2,000.
        await tester.runAsync(() async {
          await snapshotRepo.upsertDailyBalance(
            accountId: cashId,
            recordDate: '2026-12-09',
            balanceCents: 1100000,
            now: now,
          );
        });
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('first_cycle_fallback_banner')), findsNothing);
        expect(find.text('¥2,000.00'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'PaydayExpenseTab never spins forever when cycle materialization fails and recovers cleanly on retry',
      (WidgetTester tester) async {
        final now = DateTime(2026, 12, 12, 10, 0);
        await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 1000000,
          initialDateKey: '2026-12-10',
          now: now,
        );
        await payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: true,
            paydayDay: 10,
            shiftWeekendToFriday: true,
          ),
        );
        // Frozen neighbors leaving zero calendar days for 2026-12 (currentCycleKey).
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-11-10',
            endDate: '2026-12-10',
            isManualOverride: true,
          ),
        );
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2027-01',
            startDate: '2026-12-10',
            endDate: '2026-12-10',
            isManualOverride: true,
          ),
        );

        await pumpAnalytics(tester);
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byKey(const Key('payday_cycle_error_card')), findsOneWidget);
        expect(find.byKey(const Key('retry_cycle_sync_button')), findsOneWidget);
        // Falls back to latest eligible cycle ('2026-11') when current cycle fails.
        expect(find.byKey(const Key('payday_spending_hero_card')), findsOneWidget);

        // Fix the blocking neighbor and retry; error card clears and 2026-12 renders.
        await (db.delete(db.payCycles)
              ..where((t) => t.cycleKey.equals('2027-01')))
            .go();
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-11-10',
            endDate: '2026-12-09',
            isManualOverride: false,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('retry_cycle_sync_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('payday_cycle_error_card')), findsNothing);
        expect(find.byKey(const Key('payday_spending_hero_card')), findsOneWidget);
        expect(find.textContaining('12.10'), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'PaydayExpenseTab shows error card instead of infinite spinner when no fallback cycle exists',
      (WidgetTester tester) async {
        await payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: true,
            paydayDay: 10,
            shiftWeekendToFriday: true,
          ),
        );
        // Only a future cycle exists (starts after todayKey) so no eligible cycle
        // can be evaluated, and ensureCycleExists for 2026-12 fails because
        // 2026-11/2027-01? Even simpler: override payCycleRepositoryProvider with
        // a repo that fails upsertCycle, or use future cycle + failing repo.
        final failingRepo = _FailingUpsertPayCycleRepository(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              todayKeyProvider.overrideWithValue(todayKey),
              payCycleRepositoryProvider.overrideWithValue(failingRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
              home: const AnalyticsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byKey(const Key('payday_cycle_error_card')), findsOneWidget);
        expect(find.byKey(const Key('retry_cycle_sync_button')), findsOneWidget);

        // Allow upsertCycle to succeed and tap retry.
        failingRepo.shouldFail = false;
        await tester.tap(find.byKey(const Key('retry_cycle_sync_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('payday_cycle_error_card')), findsNothing);
        expect(find.byKey(const Key('payday_spending_hero_card')), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'TrendStructureTab renders 5-segment range bar and includes liabilities in default 净资产 structure, evolution, and ranking',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester);

        expect(find.byKey(const Key('trend_range_bar')), findsOneWidget);
        for (final item in TrendRange.values) {
          expect(
            find.byKey(Key('range_segment_${item.name}')),
            findsOneWidget,
          );
          expect(find.text(item.displayName), findsOneWidget);
        }

        final listFinder = find.byKey(const Key('trend_structure_list'));
        await scrollUntilFound(
          tester,
          find.byKey(const Key('macro_structure_card')),
          listFinder,
        );
        expect(find.text('资产与负债结构'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('macro_structure_card')),
            matching: find.text('负债'),
          ),
          findsWidgets,
        );

        await scrollUntilFound(
          tester,
          find.byKey(const Key('monthly_stacked_chart_card')),
          listFinder,
        );
        expect(find.text('资产与负债演进'), findsOneWidget);

        await scrollUntilFound(
          tester,
          find.byKey(const Key('account_ranking_card')),
          listFinder,
        );
        expect(find.text('账户排行'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('account_ranking_card')),
            matching: find.text('招行信用卡'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('account_ranking_card')),
            matching: find.text('-¥2,500.00'),
          ),
          findsOneWidget,
        );

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      '总结 tab toggles 按月/按年 yearly view and supports quick year-month picker sheet',
      (WidgetTester tester) async {
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester);

        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('summary_period_mode_toggle')), findsOneWidget);
        expect(find.byKey(const Key('monthly_summary_hero_card')), findsOneWidget);

        // Quick year/month picker jumps directly to 2026年11月
        await tester.tap(find.byKey(const Key('summary_period_picker_trigger')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('picker_year_2026')), findsOneWidget);
        expect(find.byKey(const Key('picker_month_11')), findsOneWidget);

        await tester.tap(find.byKey(const Key('picker_month_11')));
        await tester.pumpAndSettle();
        expect(find.text('2026年11月'), findsOneWidget);

        // Switch to 按年
        await tester.tap(find.byKey(const Key('summary_mode_yearly')));
        await tester.pumpAndSettle();
        expect(find.text('2026年'), findsOneWidget);
        expect(find.byKey(const Key('yearly_summary_hero_card')), findsOneWidget);
        expect(find.byKey(const Key('yearly_monthly_bar_card')), findsOneWidget);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      '含未计入 toggle is hidden when no excluded account exists, and toggles both 走势与结构 and 总结 when present',
      (WidgetTester tester) async {
        // Case 1: no excluded accounts -> toggle hidden
        await seedMultiMonthPortfolio();
        await pumpAnalytics(tester);
        expect(
          find.byKey(const Key('analytics_include_excluded_toggle')),
          findsNothing,
        );

        // Case 2: add an excluded investment account
        final fundId = await accountRepo.createAccount(
          name: '长期基金',
          category: AssetCategory.investment,
          iconKey: 'fund',
          accentColor: 0xFF7C3AED,
          includeInTotal: false,
          initialBalanceCents: 100000, // 1,000.00
          initialDateKey: '2026-11-30',
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: fundId,
          recordDate: '2026-12-12',
          balanceCents: 300000, // 3,000.00 (+2,000.00 in Dec)
        );
        await tester.pumpAndSettle();

        final toggleFinder =
            find.byKey(const Key('analytics_include_excluded_toggle'));
        expect(toggleFinder, findsOneWidget);

        // Default OFF: TrendStructureTab excludes 长期基金 (NW remains ¥17,000.00)
        expect(find.text('¥17,000.00'), findsWidgets);
        expect(find.text('¥20,000.00'), findsNothing);

        // Turn ON 含未计入 -> TrendStructureTab includes 长期基金 (NW = ¥20,000.00)
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(find.text('¥20,000.00'), findsWidgets);

        final trendList = find.byKey(const Key('trend_structure_list'));
        await scrollUntilFound(
          tester,
          find.byKey(const Key('account_ranking_card')),
          trendList,
        );
        expect(find.text('长期基金'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('account_ranking_card')),
            matching: find.text('不计入'),
          ),
          findsOneWidget,
        );

        // Shared with 总结 tab: end NW = ¥20,000.00, delta = +¥6,000.00 (+4000 +2000)
        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();
        expect(toggleFinder, findsOneWidget);
        expect(find.text('¥20,000.00'), findsWidgets);
        expect(
          find.descendant(
            of: find.byKey(const Key('monthly_summary_hero_card')),
            matching: find.text('+¥6,000.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('monthly_account_delta_card')),
            matching: find.text('不计入'),
          ),
          findsOneWidget,
        );

        // PaydayExpenseTab hides 含未计入 toggle
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();
        expect(toggleFinder, findsNothing);

        // Back to 总结 & turn OFF -> reverts to ¥17,000.00
        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(find.text('¥17,000.00'), findsWidgets);
        expect(find.text('¥20,000.00'), findsNothing);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'Yearly summary bar chart rounds bottom corners for negative net worth and uses semantic.negative color',
      (WidgetTester tester) async {
        final cashId = await accountRepo.createAccount(
          name: '现金',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF10B981,
          initialBalanceCents: 100000, // 1,000
          initialDateKey: '2026-11-30',
        );
        final loanId = await accountRepo.createAccount(
          name: '花呗',
          category: AssetCategory.liability,
          iconKey: 'huabei',
          accentColor: 0xFF0284C7,
          initialBalanceCents: 300000, // 3,000 -> NW = -2,000 in Nov
          initialDateKey: '2026-11-30',
        );
        expect(cashId, isNotEmpty);
        await snapshotRepo.upsertDailyBalance(
          accountId: loanId,
          recordDate: '2026-12-12',
          balanceCents: 500000, // 5,000 -> NW drops further to -4,000 in Dec
        );

        await pumpAnalytics(
          tester,
          colorScheme: GainLossColorScheme.redUpGreenDown,
        );
        await tester.tap(find.text('总结'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('summary_mode_yearly')));
        await tester.pumpAndSettle();

        final barChart = tester.widget<BarChart>(
          find.descendant(
            of: find.byKey(const Key('yearly_monthly_bar_card')),
            matching: find.byType(BarChart),
          ),
        );
        final decRod = barChart.data.barGroups.last.barRods.single;
        final element = tester.element(
          find.byKey(const Key('yearly_monthly_bar_card')),
        );
        final semantic = SemanticColors.of(element);

        expect(decRod.toY, lessThan(0));
        expect(
          decRod.borderRadius,
          const BorderRadius.vertical(bottom: Radius.circular(6)),
        );
        expect(decRod.color, semantic.negative);

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'PaydayExpenseTab displays 账面变化 card with signed deltas even before payday is enabled, respects privacy masking, and fits 360x780',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final cashId = await accountRepo.createAccount(
          name: '现金',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF10B981,
          initialBalanceCents: 200000, // 2,000 on Nov 30
          initialDateKey: '2026-11-30',
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cashId,
          recordDate: '2026-12-07',
          balanceCents: 119200, // 1,192 on Dec 7
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cashId,
          recordDate: '2026-12-12',
          balanceCents: 85000, // 850 on Dec 12 (todayKey)
        );

        await pumpAnalytics(tester);
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        final card = find.byKey(const Key('recent_balance_changes_card'));
        expect(card, findsOneWidget);
        expect(find.text('账面变化'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('recent_change_since_last')),
            matching: find.text('12-07 → 12-12 · 5天'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('recent_change_since_last')),
            matching: find.text('-¥342.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('recent_change_since_last')),
            matching: find.text('-¥68.40'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('recent_change_since_period_start')),
            matching: find.text('11-30 → 12-12 · 12天'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('recent_change_since_period_start')),
            matching: find.text('-¥1,150.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text('流动资金 − 负债')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Toggle privacy eye mask -> amounts replaced with ••••••
        await tester.tap(find.byKey(const Key('analytics_eye_toggle_button')));
        await tester.pumpAndSettle();
        expect(find.text('-¥342.00'), findsNothing);
        expect(
          find.descendant(
            of: card,
            matching: find.text(AmountText.maskedPlaceholder),
          ),
          findsNWidgets(4),
        );

        await cleanupTreeAndDb(tester);
      },
    );

    testWidgets(
      'PaydayExpenseTab masks _AdjustmentSheet amount in privacy mode, writes null cycleKey, shows 已含排除项 even when net exclusion is 0, and stays overflow-free at 360x640 @ 1.3x',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final cmbId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 1000000, // 10,000 on Dec 9
          initialDateKey: '2026-12-09',
          now: DateTime(2026, 12, 9, 9),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cmbId,
          recordDate: '2026-12-12',
          balanceCents: 1500000, // +5,000 unexcluded -> negative spending warning!
          now: DateTime(2026, 12, 12, 9),
        );
        // Add offsetting inflow + toInvestment (net 0) so hasAdjustments is still true!
        await payCycleRepo.addAdjustment(
          recordDate: '2026-12-10',
          type: AdjustmentType.otherInflow,
          amountCents: 100000,
          label: '朋友转入',
          now: DateTime(2026, 12, 10, 9),
        );
        await payCycleRepo.addAdjustment(
          recordDate: '2026-12-11',
          type: AdjustmentType.toInvestment,
          amountCents: 100000,
          label: '定投转出',
          now: DateTime(2026, 12, 11, 9),
        );
        await payCycleRepo.saveConfig(
          const PaydayConfig(paydayEnabled: true, paydayDay: 10),
        );
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-12',
            startDate: '2026-12-10',
            endDate: '2027-01-09',
            isManualOverride: false,
          ),
        );

        await pumpAnalytics(tester, masked: true);
        await tester.tap(find.text('消费推算'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('negative_spending_banner')), findsOneWidget);
        expect(find.textContaining('已含排除项'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Open quick add exclusion while masked -> amount TextField has obscureText == true.
        await scrollUntilFound(
          tester,
          find.byKey(const Key('quick_add_exclusion_button')),
          find.byKey(const Key('payday_expense_list')),
        );
        await tester.tap(find.byKey(const Key('quick_add_exclusion_button')));
        await tester.pumpAndSettle();

        final amountField = tester.widget<TextField>(
          find.byKey(const Key('adjustment_amount_field')),
        );
        expect(amountField.obscureText, isTrue);

        await tester.enterText(
          find.byKey(const Key('adjustment_amount_field')),
          '8000',
        );
        await tester.tap(find.text('保存记录'));
        await tester.pumpAndSettle();

        final allAdjs = await tester.runAsync(
          () => payCycleRepo.getAllAdjustments(),
        );
        final salaryAdj = allAdjs!.firstWhere((a) => a.amountCents == 800000);
        expect(salaryAdj.cycleKey, isNull);
        expect(tester.takeException(), isNull);

        await cleanupTreeAndDb(tester);
      },
    );
  });
}

class _FailingUpsertPayCycleRepository extends PayCycleRepository {
  _FailingUpsertPayCycleRepository(super.db);

  bool shouldFail = true;

  @override
  Future<void> upsertCycle(PayCycleRow cycle) async {
    if (shouldFail) {
      throw StateError('Simulated cycle creation failure');
    }
    return super.upsertCycle(cycle);
  }
}

class _AlwaysMaskedNotifier extends AmountMaskedNotifier {
  @override
  bool build() => true;
}
