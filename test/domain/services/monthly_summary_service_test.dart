import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/services/monthly_summary_service.dart';
import 'package:flutter_test/flutter_test.dart';

AccountRow _account({
  required String id,
  required String name,
  required AssetCategory category,
  int sortOrder = 0,
  bool includeInTotal = true,
}) {
  return AccountRow(
    id: id,
    name: name,
    category: category.storageValue,
    iconKey: id,
    accentColor: 0xFF007AFF,
    sortOrder: sortOrder,
    includeInTotal: includeInTotal,
    isArchived: false,
    createdAt: '2025-01-01T00:00:00.000000Z',
  );
}

BalanceSnapshotRow _snapshot({
  required String accountId,
  required String date,
  required int cents,
}) {
  return BalanceSnapshotRow(
    accountId: accountId,
    recordDate: date,
    balanceCents: cents,
    updatedAt: '${date}T12:00:00.000000Z',
  );
}

void main() {
  const service = MonthlySummaryService();

  group('MonthlySummaryService', () {
    test(
      'computes month net change vs previous month-end, peak/trough with exact dates, debt ratio delta, and account delta ranking sorted by absolute change',
      () {
        final accounts = [
          _account(
            id: 'cmb',
            name: '招商银行',
            category: AssetCategory.liquid,
            sortOrder: 0,
          ),
          _account(
            id: 'wechat',
            name: '微信',
            category: AssetCategory.liquid,
            sortOrder: 1,
          ),
          _account(
            id: 'fund',
            name: '基金',
            category: AssetCategory.investment,
            sortOrder: 2,
          ),
          _account(
            id: 'cc',
            name: '信用卡',
            category: AssetCategory.liability,
            sortOrder: 3,
          ),
        ];

        final snapshots = [
          // Previous month baseline (Nov 30):
          // assets = 1,000,000 + 200,000 + 300,000 = 1,500,000
          // liability = 300,000 -> netWorth = 1,200,000, debtRatio = 0.2
          _snapshot(accountId: 'cmb', date: '2026-11-25', cents: 1000000),
          _snapshot(accountId: 'wechat', date: '2026-11-25', cents: 200000),
          _snapshot(accountId: 'fund', date: '2026-11-25', cents: 300000),
          _snapshot(accountId: 'cc', date: '2026-11-25', cents: 300000),

          // Dec 5 trough: wechat drops to 50,000 -> netWorth = 1,050,000
          _snapshot(accountId: 'wechat', date: '2026-12-05', cents: 50000),

          // Dec 15 peak: cmb rises to 1,600,000 -> netWorth = 1,650,000
          _snapshot(accountId: 'cmb', date: '2026-12-15', cents: 1600000),

          // Dec 28 end state:
          // cmb = 1,320,000 (+320,000 vs Nov 30)
          // wechat = 114,000 (-86,000 vs Nov 30)
          // fund = 300,000 (unchanged -> excluded from accountDeltas)
          // cc = 184,000 (-116,000 vs Nov 30)
          // endAsset = 1,734,000, endLiab = 184,000 -> endNetWorth = 1,550,000
          _snapshot(accountId: 'cmb', date: '2026-12-28', cents: 1320000),
          _snapshot(accountId: 'wechat', date: '2026-12-28', cents: 114000),
          _snapshot(accountId: 'cc', date: '2026-12-28', cents: 184000),
        ];

        final summary = service.buildSummary(
          year: 2026,
          month: 12,
          todayKey: '2027-01-05',
          accounts: accounts,
          snapshots: snapshots,
        );

        expect(summary.year, 2026);
        expect(summary.month, 12);
        expect(summary.startRefDate, '2026-11-30');
        expect(summary.endRefDate, '2026-12-31');
        expect(summary.isFirstMonthFallback, isFalse);

        // End net worth: 1,320,000 + 114,000 + 300,000 - 184,000 = 1,550,000
        expect(summary.endNetWorthCents, 1550000);
        // Net change: 1,550,000 - 1,200,000 = +350,000
        expect(summary.netChangeCents, 350000);
        expect(summary.netChangeRatio, closeTo(350000 / 1200000, 1e-12));

        expect(summary.peakNetWorthCents, 1650000);
        expect(summary.peakDateKey, '2026-12-15');
        expect(summary.troughNetWorthCents, 1050000);
        expect(summary.troughDateKey, '2026-12-05');

        final expectedEndDebtRatio = 184000 / 1734000;
        const expectedStartDebtRatio = 300000 / 1500000;
        expect(summary.endDebtRatio, closeTo(expectedEndDebtRatio, 1e-12));
        expect(
          summary.debtRatioDelta,
          closeTo(expectedEndDebtRatio - expectedStartDebtRatio, 1e-12),
        );

        // Account deltas sorted by abs(deltaCents) descending:
        // cmb: +320,000 (abs 320,000)
        // cc: -116,000 (abs 116,000)
        // wechat: -86,000 (abs 86,000)
        // fund: 0 (excluded)
        expect(
          summary.accountDeltas.map((d) => d.accountId).toList(),
          ['cmb', 'cc', 'wechat'],
        );
        expect(summary.accountDeltas[0].startCents, 1000000);
        expect(summary.accountDeltas[0].endCents, 1320000);
        expect(summary.accountDeltas[0].deltaCents, 320000);
        expect(summary.accountDeltas[1].deltaCents, -116000);
        expect(summary.accountDeltas[2].deltaCents, -86000);
      },
    );

    test(
      'first-ever month falls back baseline from previous month-end to earliest snapshot date in that month',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(id: 'wechat', name: '微信', category: AssetCategory.liquid),
        ];

        final snapshots = [
          // First-ever snapshot is Dec 10 (no prior month snapshots).
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 500000),
          _snapshot(accountId: 'wechat', date: '2026-12-12', cents: 100000),
          _snapshot(accountId: 'cmb', date: '2026-12-18', cents: 650000),
        ];

        final summary = service.buildSummary(
          year: 2026,
          month: 12,
          todayKey: '2026-12-20',
          accounts: accounts,
          snapshots: snapshots,
        );

        expect(summary.isFirstMonthFallback, isTrue);
        expect(summary.startRefDate, '2026-12-10');
        expect(summary.endRefDate, '2026-12-20');
        expect(summary.endNetWorthCents, 750000);
        // Baseline on Dec 10 = 500,000 -> change = +250,000 (+50%).
        expect(summary.netChangeCents, 250000);
        expect(summary.netChangeRatio, closeTo(0.5, 1e-12));

        // Trough must NOT be a fake 0 on Dec 1..Dec 9!
        expect(summary.troughNetWorthCents, 500000);
        expect(summary.troughDateKey, '2026-12-10');
        expect(summary.peakNetWorthCents, 750000);
        expect(summary.peakDateKey, '2026-12-18');

        expect(
          summary.accountDeltas.map((d) => d.accountId).toList(),
          ['cmb', 'wechat'],
        );
        expect(summary.accountDeltas[0].deltaCents, 150000);
        expect(summary.accountDeltas[1].deltaCents, 100000);
      },
    );

    test(
      'handles zero start net worth, negative start net worth recovery, and >100% debt ratio sentinel cleanly',
      () {
        final accounts = [
          _account(id: 'cash', name: '现金', category: AssetCategory.liquid),
          _account(id: 'cc', name: '信用卡', category: AssetCategory.liability),
        ];

        // Case 1: Start net worth == 0 -> netChangeRatio is null.
        final zeroStart = service.buildSummary(
          year: 2026,
          month: 2,
          todayKey: '2026-02-28',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cash', date: '2026-01-31', cents: 100000),
            _snapshot(accountId: 'cc', date: '2026-01-31', cents: 100000),
            _snapshot(accountId: 'cash', date: '2026-02-15', cents: 200000),
          ],
        );
        expect(zeroStart.netChangeCents, 100000);
        expect(zeroStart.netChangeRatio, isNull);

        // Case 2: Zero assets with debt -> debtRatio null and debtRatioDelta null;
        // climbing from -200,000 to -100,000 gives +50% netChangeRatio.
        final debtRecovery = service.buildSummary(
          year: 2026,
          month: 1,
          todayKey: '2026-01-31',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cc', date: '2025-12-31', cents: 200000),
            _snapshot(accountId: 'cc', date: '2026-01-20', cents: 100000),
          ],
        );
        expect(debtRecovery.startRefDate, '2025-12-31');
        expect(debtRecovery.endNetWorthCents, -100000);
        expect(debtRecovery.netChangeCents, 100000);
        expect(debtRecovery.netChangeRatio, closeTo(0.5, 1e-12));
        expect(debtRecovery.endDebtRatio, isNull);
        expect(debtRecovery.debtRatioDelta, isNull);

        // Case 3: Empty snapshots return clean zero summary without throwing.
        final emptySummary = service.buildSummary(
          year: 2026,
          month: 12,
          todayKey: '2026-12-15',
          accounts: accounts,
          snapshots: const [],
        );
        expect(emptySummary.endNetWorthCents, 0);
        expect(emptySummary.netChangeCents, 0);
        expect(emptySummary.netChangeRatio, isNull);
        expect(emptySummary.endDebtRatio, 0.0);
        expect(emptySummary.debtRatioDelta, 0.0);
        expect(emptySummary.accountDeltas, isEmpty);
        expect(emptySummary.isFirstMonthFallback, isFalse);

        // Case 4: Single-day first-ever month (earliest == todayKey).
        final singleDay = service.buildSummary(
          year: 2026,
          month: 12,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cash', date: '2026-12-10', cents: 50000),
          ],
        );
        expect(singleDay.isFirstMonthFallback, isTrue);
        expect(singleDay.startRefDate, '2026-12-10');
        expect(singleDay.endRefDate, '2026-12-10');
        expect(singleDay.netChangeCents, 0);
        expect(singleDay.netChangeRatio, 0.0);
        expect(singleDay.peakDateKey, '2026-12-10');
        expect(singleDay.troughDateKey, '2026-12-10');
        expect(singleDay.accountDeltas, isEmpty);
      },
    );

    test(
      'rejects future months whose first day is strictly after todayKey',
      () {
        final accounts = [
          _account(id: 'cash', name: '现金', category: AssetCategory.liquid),
        ];

        expect(
          () => service.buildSummary(
            year: 2027,
            month: 1,
            todayKey: '2026-12-15',
            accounts: accounts,
            snapshots: const [],
          ),
          throwsArgumentError,
        );

        expect(
          () => service.buildSummary(
            year: 2026,
            month: 12,
            todayKey: '2026-11-30',
            accounts: accounts,
            snapshots: const [],
          ),
          throwsArgumentError,
        );
      },
    );

    test(
      'buildYearlySummary aggregates 12 monthly bars, excludes includeInTotal=false, and computes yearly peak/trough and account deltas',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(
            id: 'ignored',
            name: '暂不计入卡',
            category: AssetCategory.liquid,
            includeInTotal: false,
          ),
          _account(id: 'cc', name: '信用卡', category: AssetCategory.liability),
        ];
        final snapshots = [
          // 2025-12-31 baseline: cmb 100,000 - cc 20,000 = 80,000
          _snapshot(accountId: 'cmb', date: '2025-12-20', cents: 100000),
          _snapshot(accountId: 'cc', date: '2025-12-20', cents: 20000),
          _snapshot(accountId: 'ignored', date: '2025-12-20', cents: 999999),
          // 2026-03 trough: cmb drops to 60,000 -> NW = 40,000
          _snapshot(accountId: 'cmb', date: '2026-03-10', cents: 60000),
          // 2026-08 peak: cmb rises to 200,000 -> NW = 180,000
          _snapshot(accountId: 'cmb', date: '2026-08-15', cents: 200000),
          // 2026-12 end: cmb 150,000, cc 10,000 -> NW = 140,000
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 150000),
          _snapshot(accountId: 'cc', date: '2026-12-10', cents: 10000),
          _snapshot(accountId: 'ignored', date: '2026-12-10', cents: 1234567),
        ];

        final yearly = service.buildYearlySummary(
          year: 2026,
          todayKey: '2026-12-12',
          accounts: accounts,
          snapshots: snapshots,
        );

        expect(yearly.year, 2026);
        expect(yearly.startRefDate, '2025-12-31');
        expect(yearly.endRefDate, '2026-12-12');
        expect(yearly.endNetWorthCents, 140000);
        expect(yearly.netChangeCents, 60000);
        expect(yearly.peakNetWorthCents, 180000);
        expect(yearly.peakDateKey, '2026-08-15');
        expect(yearly.troughNetWorthCents, 40000);
        expect(yearly.troughDateKey, '2026-03-10');
        expect(yearly.monthlyPoints, hasLength(12));
        expect(yearly.monthlyPoints.first.month, 1);
        expect(yearly.monthlyPoints.last.month, 12);
        expect(
          yearly.accountDeltas.map((d) => d.accountId).toList(),
          ['cmb', 'cc'],
        );
        expect(yearly.accountDeltas.first.deltaCents, 50000);
        expect(yearly.accountDeltas.last.deltaCents, -10000);

        // With includeExcluded=true, both monthly & yearly summaries include ignored account
        final monthlyWithExcluded = service.buildSummary(
          year: 2026,
          month: 12,
          todayKey: '2026-12-12',
          accounts: accounts,
          snapshots: snapshots,
          includeExcluded: true,
        );
        expect(monthlyWithExcluded.endNetWorthCents, 1374567);
        expect(
          monthlyWithExcluded.accountDeltas
              .firstWhere((d) => d.accountId == 'ignored')
              .includeInTotal,
          isFalse,
        );

        final yearlyWithExcluded = service.buildYearlySummary(
          year: 2026,
          todayKey: '2026-12-12',
          accounts: accounts,
          snapshots: snapshots,
          includeExcluded: true,
        );
        expect(yearlyWithExcluded.endNetWorthCents, 1374567);
        expect(yearlyWithExcluded.netChangeCents, 60000 + (1234567 - 999999));
      },
    );
  });
}
