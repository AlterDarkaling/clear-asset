import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/valuation_engine.dart';
import 'package:flutter_test/flutter_test.dart';

AccountRow _account({
  required String id,
  required String name,
  required AssetCategory category,
  int sortOrder = 0,
  bool includeInTotal = true,
  bool isArchived = false,
  String? archivedAt,
}) {
  return AccountRow(
    id: id,
    name: name,
    category: category.storageValue,
    iconKey: id,
    accentColor: 0xFF007AFF,
    sortOrder: sortOrder,
    includeInTotal: includeInTotal,
    isArchived: isArchived,
    archivedAt: archivedAt,
    createdAt: '2025-01-01T00:00:00.000000Z',
  );
}

BalanceSnapshotRow _snapshot({
  required String accountId,
  required String date,
  required int cents,
  String updatedAt = '2026-12-01T12:00:00.000000Z',
}) {
  return BalanceSnapshotRow(
    accountId: accountId,
    recordDate: date,
    balanceCents: cents,
    updatedAt: updatedAt,
  );
}

void main() {
  const engine = ValuationEngine();

  group('ValuationEngine carry-forward & valuation', () {
    test(
      'carry-forward computes unchanged accounts from latest prior date and handles intraday transfer collapse',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(id: 'wechat', name: '微信', category: AssetCategory.liquid),
          _account(
            id: 'fund',
            name: '沪深300基金',
            category: AssetCategory.investment,
          ),
          _account(
            id: 'cc',
            name: '招商信用卡',
            category: AssetCategory.liability,
          ),
        ];

        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-12-01', cents: 1000000),
          _snapshot(accountId: 'wechat', date: '2026-12-01', cents: 200000),
          _snapshot(accountId: 'fund', date: '2026-12-01', cents: 500000),
          _snapshot(accountId: 'cc', date: '2026-12-01', cents: 100000),
          // Intraday transfer: CMB -300000, WeChat +300000 on 2026-12-03.
          // Even if duplicate same-day rows exist in memory, latest updatedAt wins.
          _snapshot(
            accountId: 'cmb',
            date: '2026-12-03',
            cents: 900000,
            updatedAt: '2026-12-03T09:00:00.000000Z',
          ),
          _snapshot(
            accountId: 'cmb',
            date: '2026-12-03',
            cents: 700000,
            updatedAt: '2026-12-03T18:00:00.000000Z',
          ),
          _snapshot(
            accountId: 'wechat',
            date: '2026-12-03',
            cents: 500000,
            updatedAt: '2026-12-03T18:05:00.000000Z',
          ),
        ];

        // Before first snapshot -> 0.
        expect(engine.effectiveBalanceOn('cmb', '2026-11-30', snapshots), 0);

        // On 2026-12-05: fund and cc carry forward from Dec 1; cmb & wechat from Dec 3.
        expect(
          engine.effectiveBalanceOn('cmb', '2026-12-05', snapshots),
          700000,
        );
        expect(
          engine.effectiveBalanceOn('wechat', '2026-12-05', snapshots),
          500000,
        );
        expect(
          engine.effectiveBalanceOn('fund', '2026-12-05', snapshots),
          500000,
        );
        expect(
          engine.effectiveBalanceOn('cc', '2026-12-05', snapshots),
          100000,
        );

        final dec1 = engine.evaluateOn('2026-12-01', accounts, snapshots);
        final dec3 = engine.evaluateOn('2026-12-03', accounts, snapshots);
        final dec5 = engine.evaluateOn('2026-12-05', accounts, snapshots);

        // Transfer between CMB and WeChat leaves totalLiquid and netWorth invariant.
        expect(dec1.totalLiquidCents, 1200000);
        expect(dec3.totalLiquidCents, 1200000);
        expect(dec5.totalLiquidCents, 1200000);
        expect(dec5.totalInvestmentCents, 500000);
        expect(dec5.totalAssetCents, 1700000);
        expect(dec5.totalLiabilityCents, 100000);
        expect(dec5.netWorthCents, 1600000);
        expect(dec5.liquidNetWorthCents, 1100000);
        expect(dec5.debtRatio, closeTo(100000 / 1700000, 1e-12));
      },
    );

    test(
      'backfill on Dec 5 changes Dec 5..Dec 9 totals without altering Dec 10',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        ];

        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-12-01', cents: 100000),
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 300000),
          // Backfilled out-of-order snapshot on Dec 5.
          _snapshot(accountId: 'cmb', date: '2026-12-05', cents: 200000),
        ];

        for (var day = 1; day <= 4; day++) {
          final key = '2026-12-${day.toString().padLeft(2, '0')}';
          expect(
            engine.evaluateOn(key, accounts, snapshots).netWorthCents,
            100000,
          );
        }
        for (var day = 5; day <= 9; day++) {
          final key = '2026-12-${day.toString().padLeft(2, '0')}';
          expect(
            engine.evaluateOn(key, accounts, snapshots).netWorthCents,
            200000,
          );
        }
        expect(
          engine.evaluateOn('2026-12-10', accounts, snapshots).netWorthCents,
          300000,
        );
        expect(
          engine.evaluateOn('2026-12-15', accounts, snapshots).netWorthCents,
          300000,
        );
      },
    );

    test(
      'zero assets with 200000 liability yields netWorth -200000 and debtRatio null (>100% sentinel) without division error',
      () {
        final accounts = [
          _account(id: 'cash', name: '现金', category: AssetCategory.liquid),
          _account(id: 'cc', name: '信用卡', category: AssetCategory.liability),
        ];

        final debtOnlySnapshots = [
          _snapshot(accountId: 'cash', date: '2026-12-01', cents: 0),
          _snapshot(accountId: 'cc', date: '2026-12-01', cents: 200000),
        ];

        final debtOnly = engine.evaluateOn(
          '2026-12-01',
          accounts,
          debtOnlySnapshots,
        );
        expect(debtOnly.totalAssetCents, 0);
        expect(debtOnly.totalLiabilityCents, 200000);
        expect(debtOnly.netWorthCents, -200000);
        expect(debtOnly.liquidNetWorthCents, -200000);
        expect(debtOnly.debtRatio, isNull);

        // Both asset and liability 0 -> debtRatio 0.0 (not null, not NaN).
        final allZero = engine.evaluateOn('2026-12-01', accounts, const []);
        expect(allZero.totalAssetCents, 0);
        expect(allZero.totalLiabilityCents, 0);
        expect(allZero.netWorthCents, 0);
        expect(allZero.debtRatio, 0.0);
      },
    );

    test(
      'archived accounts preserve historical valuation before archive date and contribute 0 after archive',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(
            id: 'old_bank',
            name: '旧储蓄卡',
            category: AssetCategory.liquid,
            isArchived: true,
            archivedAt: '2026-12-10',
          ),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-12-01', cents: 100000),
          _snapshot(accountId: 'old_bank', date: '2026-12-01', cents: 50000),
          // Zeroed on archive date.
          _snapshot(accountId: 'old_bank', date: '2026-12-10', cents: 0),
        ];

        expect(
          engine.evaluateOn('2026-12-05', accounts, snapshots).totalAssetCents,
          150000,
        );
        expect(
          engine.evaluateOn('2026-12-10', accounts, snapshots).totalAssetCents,
          100000,
        );
      },
    );
  });

  group('ValuationEngine trend series & sampling', () {
    test(
      'single-day new user produces 1 point on earliestSnapshotDate with zero leading fake zero days',
      () {
        final accounts = [
          _account(id: 'wechat', name: '微信', category: AssetCategory.liquid),
        ];
        final snapshots = [
          _snapshot(accountId: 'wechat', date: '2026-12-10', cents: 88800),
        ];

        expect(engine.earliestSnapshotDate(const []), isNull);
        expect(engine.earliestSnapshotDate(snapshots), '2026-12-10');

        for (final range in TrendRange.values) {
          final series = engine.buildTrendSeries(
            metric: TrendMetric.netWorth,
            range: range,
            todayKey: '2026-12-10',
            accounts: accounts,
            snapshots: snapshots,
          );
          expect(
            series,
            const [
              TrendPoint(
                dateKey: '2026-12-10',
                valueCents: 88800,
                deltaFromPreviousCents: null,
              ),
            ],
            reason: 'Expected single point for range $range',
          );
        }

        // Empty snapshots -> empty series.
        expect(
          engine.buildTrendSeries(
            metric: TrendMetric.netWorth,
            range: TrendRange.days7,
            todayKey: '2026-12-10',
            accounts: accounts,
            snapshots: const [],
          ),
          isEmpty,
        );

        // Partial 3-day history under days7/days30 -> 3 points, zero fake leading days.
        final threeDaySnapshots = [
          _snapshot(accountId: 'wechat', date: '2026-12-08', cents: 10000),
          _snapshot(accountId: 'wechat', date: '2026-12-10', cents: 15000),
        ];
        final partial7 = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.days7,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: threeDaySnapshots,
        );
        expect(
          partial7.map((p) => p.dateKey).toList(),
          ['2026-12-08', '2026-12-09', '2026-12-10'],
        );
        expect(partial7.map((p) => p.valueCents).toList(), [
          10000,
          10000,
          15000,
        ]);
      },
    );

    test(
      'sampling rules: days7/days30 daily, monthly takes month-end (today for current month), yearly takes year-end, all adapts (>90d weekly, >365d monthly) and preserves first & latest points',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(id: 'cc', name: '信用卡', category: AssetCategory.liability),
        ];

        // 1. Short span (<=90d) and days7/days30.
        final shortSnapshots = [
          _snapshot(accountId: 'cmb', date: '2026-10-01', cents: 100000),
          _snapshot(accountId: 'cmb', date: '2026-11-15', cents: 150000),
          _snapshot(accountId: 'cmb', date: '2026-12-08', cents: 180000),
          _snapshot(accountId: 'cc', date: '2026-12-09', cents: 20000),
        ];

        final days7 = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.days7,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: shortSnapshots,
        );
        expect(days7.length, 7);
        expect(days7.first.dateKey, '2026-12-04');
        expect(days7.last.dateKey, '2026-12-10');
        expect(days7.first.deltaFromPreviousCents, isNull);
        // Dec 7 = 150000, Dec 8 = 180000 (+30000), Dec 9 = 160000 (-20000).
        expect(days7[4].dateKey, '2026-12-08');
        expect(days7[4].valueCents, 180000);
        expect(days7[4].deltaFromPreviousCents, 30000);
        expect(days7[5].dateKey, '2026-12-09');
        expect(days7[5].valueCents, 160000);
        expect(days7[5].deltaFromPreviousCents, -20000);

        // Liability metric check.
        final days7Liab = engine.buildTrendSeries(
          metric: TrendMetric.totalLiability,
          range: TrendRange.days7,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: shortSnapshots,
        );
        expect(days7Liab.last.valueCents, 20000);
        expect(days7Liab[5].deltaFromPreviousCents, 20000);

        final days30 = engine.buildTrendSeries(
          metric: TrendMetric.totalAsset,
          range: TrendRange.days30,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: shortSnapshots,
        );
        expect(days30.length, 30);
        expect(days30.first.dateKey, '2026-11-11');
        expect(days30.last.dateKey, '2026-12-10');
        expect(days30.last.valueCents, 180000);

        // Monthly: Oct end, Nov end, current month -> todayKey.
        final monthly = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.monthly,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: shortSnapshots,
        );
        expect(
          monthly.map((p) => p.dateKey).toList(),
          ['2026-10-31', '2026-11-30', '2026-12-10'],
        );
        expect(monthly.map((p) => p.valueCents).toList(), [
          100000,
          150000,
          160000,
        ]);

        // All with <= 90 days (Oct 1 to Dec 10 = 70 days): daily.
        final allShort = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: shortSnapshots,
        );
        expect(allShort.length, 71);
        expect(allShort.first.dateKey, '2026-10-01');
        expect(allShort.last.dateKey, '2026-12-10');

        // 2. Medium span (>90d and <=365d): weekly preserving first & latest.
        final mediumSnapshots = [
          _snapshot(accountId: 'cmb', date: '2026-06-01', cents: 100000),
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 250000),
        ];
        final allMedium = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: mediumSnapshots,
        );
        expect(allMedium.first.dateKey, '2026-06-01');
        expect(allMedium.last.dateKey, '2026-12-10');
        expect(allMedium.last.valueCents, 250000);
        // 192 days -> ~29 weekly points (far fewer than 193 daily points).
        expect(allMedium.length, inInclusiveRange(27, 30));
        expect(allMedium[1].dateKey, '2026-06-08');

        // 3. Long span (>365d): monthly preserving first & latest, plus yearly check.
        final longSnapshots = [
          _snapshot(accountId: 'cmb', date: '2024-06-15', cents: 50000),
          _snapshot(accountId: 'cmb', date: '2025-12-31', cents: 120000),
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 200000),
        ];

        final yearly = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.yearly,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: longSnapshots,
        );
        expect(
          yearly.map((p) => p.dateKey).toList(),
          ['2024-12-31', '2025-12-31', '2026-12-10'],
        );
        expect(yearly.map((p) => p.valueCents).toList(), [
          50000,
          120000,
          200000,
        ]);

        final allLong = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: longSnapshots,
        );
        expect(allLong.first.dateKey, '2024-06-15');
        expect(allLong[1].dateKey, '2024-06-30');
        expect(allLong.last.dateKey, '2026-12-10');
        // No duplicate dates and strictly ascending.
        for (var i = 1; i < allLong.length; i++) {
          expect(
            allLong[i].dateKey.compareTo(allLong[i - 1].dateKey),
            greaterThan(0),
          );
        }
        // Jun 2024..Dec 2026 = 31 months + earliest (Jun 15) = 32 points.
        expect(allLong.length, 32);

        // 4. Exact boundary checks for TrendRange.all thresholds (90 vs 91, 365 vs 366).
        final span90 = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-04-01',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-01-01', cents: 10000),
          ],
        );
        expect(span90.length, 91); // daily (0..90 inclusive)

        final span91 = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-04-02',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-01-01', cents: 10000),
          ],
        );
        expect(span91.first.dateKey, '2026-01-01');
        expect(span91.last.dateKey, '2026-04-02');
        expect(span91.length, 14); // 0, 7, ..., 91 (exact multiple of 7, no dup)

        final span365 = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2027-01-01',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-01-01', cents: 10000),
          ],
        );
        expect(span365.first.dateKey, '2026-01-01');
        expect(span365.last.dateKey, '2027-01-01');
        expect(span365.length, 54); // weekly (53*7=371 -> 0,7,...,364 + 365)

        final span366 = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2027-01-02',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-01-01', cents: 10000),
          ],
        );
        expect(span366.first.dateKey, '2026-01-01');
        expect(span366.last.dateKey, '2027-01-02');
        // Jan 1 + 12 month-ends of 2026 + Jan 2 2027 = 14 points.
        expect(span366.length, 14);
      },
    );
  });

  group('ValuationEngine category evolution & account ranking', () {
    test(
      'buildMonthlyCategoryEvolution aggregates WeChat, Alipay, and CMB into liquid while keeping fund/stock in investment',
      () {
        final accounts = [
          _account(id: 'wechat', name: '微信', category: AssetCategory.liquid),
          _account(id: 'alipay', name: '支付宝', category: AssetCategory.liquid),
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(id: 'fund', name: '基金', category: AssetCategory.investment),
          _account(id: 'stock', name: '股票', category: AssetCategory.investment),
          _account(id: 'cc', name: '信用卡', category: AssetCategory.liability),
        ];

        final snapshots = [
          _snapshot(accountId: 'wechat', date: '2026-09-10', cents: 10000),
          _snapshot(accountId: 'alipay', date: '2026-09-10', cents: 20000),
          _snapshot(accountId: 'cmb', date: '2026-09-10', cents: 30000),
          _snapshot(accountId: 'fund', date: '2026-09-10', cents: 40000),
          _snapshot(accountId: 'stock', date: '2026-09-10', cents: 50000),
          _snapshot(accountId: 'cc', date: '2026-09-10', cents: 15000),
          // Oct update.
          _snapshot(accountId: 'cmb', date: '2026-10-20', cents: 80000),
          // Nov update.
          _snapshot(accountId: 'stock', date: '2026-11-15', cents: 70000),
          // Dec update.
          _snapshot(accountId: 'wechat', date: '2026-12-05', cents: 25000),
        ];

        final allMonths = engine.buildMonthlyCategoryEvolution(
          todayKey: '2026-12-10',
          maxMonths: 12,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(allMonths, const [
          MonthlyCategoryStackPoint(
            monthKey: '2026-09',
            liquidCents: 60000,
            investmentCents: 90000,
            liabilityCents: 15000,
          ),
          MonthlyCategoryStackPoint(
            monthKey: '2026-10',
            liquidCents: 110000,
            investmentCents: 90000,
            liabilityCents: 15000,
          ),
          MonthlyCategoryStackPoint(
            monthKey: '2026-11',
            liquidCents: 110000,
            investmentCents: 110000,
            liabilityCents: 15000,
          ),
          MonthlyCategoryStackPoint(
            monthKey: '2026-12',
            liquidCents: 125000,
            investmentCents: 110000,
            liabilityCents: 15000,
          ),
        ]);

        // maxMonths truncates to most recent N months in ascending order.
        final lastTwo = engine.buildMonthlyCategoryEvolution(
          todayKey: '2026-12-10',
          maxMonths: 2,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(lastTwo.map((e) => e.monthKey).toList(), ['2026-11', '2026-12']);

        expect(
          engine.buildMonthlyCategoryEvolution(
            todayKey: '2026-12-10',
            maxMonths: 0,
            accounts: accounts,
            snapshots: snapshots,
          ),
          isEmpty,
        );
        expect(
          engine.buildMonthlyCategoryEvolution(
            todayKey: '2026-12-10',
            maxMonths: 12,
            accounts: accounts,
            snapshots: const [],
          ),
          isEmpty,
        );
      },
    );

    test(
      'buildAccountRanking ranks assets or liabilities descending and excludes archived zero accounts',
      () {
        final accounts = [
          _account(
            id: 'wechat',
            name: '微信',
            category: AssetCategory.liquid,
            sortOrder: 0,
          ),
          _account(
            id: 'cmb',
            name: '招商银行',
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
            id: 'empty_active',
            name: '零余额卡',
            category: AssetCategory.liquid,
            sortOrder: 3,
          ),
          _account(
            id: 'archived_zero',
            name: '已归档旧卡',
            category: AssetCategory.liquid,
            sortOrder: 4,
            isArchived: true,
            archivedAt: '2026-12-01',
          ),
          _account(
            id: 'cc1',
            name: '招行信用卡',
            category: AssetCategory.liability,
            sortOrder: 0,
          ),
          _account(
            id: 'cc2',
            name: '花呗',
            category: AssetCategory.liability,
            sortOrder: 1,
          ),
          _account(
            id: 'cc_zero',
            name: '白条',
            category: AssetCategory.liability,
            sortOrder: 2,
          ),
        ];

        final snapshots = [
          _snapshot(accountId: 'wechat', date: '2026-12-01', cents: 100000),
          _snapshot(accountId: 'cmb', date: '2026-12-01', cents: 500000),
          _snapshot(accountId: 'fund', date: '2026-12-01', cents: 400000),
          _snapshot(accountId: 'archived_zero', date: '2026-12-01', cents: 0),
          _snapshot(accountId: 'cc1', date: '2026-12-01', cents: 300000),
          _snapshot(accountId: 'cc2', date: '2026-12-01', cents: 100000),
          _snapshot(accountId: 'cc_zero', date: '2026-12-01', cents: 0),
        ];

        final netWorthRank = engine.buildAccountRanking(
          dateKey: '2026-12-10',
          scope: TrendMetric.netWorth,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(
          netWorthRank.map((e) => e.accountId).toList(),
          ['cmb', 'fund', 'cc1', 'wechat', 'cc2', 'empty_active'],
        );
        expect(netWorthRank[0].shareRatio, closeTo(500000 / 1400000, 1e-12));
        expect(netWorthRank[1].shareRatio, closeTo(400000 / 1400000, 1e-12));
        expect(netWorthRank[2].shareRatio, closeTo(300000 / 1400000, 1e-12));
        expect(netWorthRank[3].shareRatio, closeTo(100000 / 1400000, 1e-12));
        expect(netWorthRank[4].shareRatio, closeTo(100000 / 1400000, 1e-12));
        expect(netWorthRank[5].shareRatio, 0.0);

        final assetOnlyRank = engine.buildAccountRanking(
          dateKey: '2026-12-10',
          scope: TrendMetric.totalAsset,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(
          assetOnlyRank.map((e) => e.accountId).toList(),
          ['cmb', 'fund', 'wechat', 'empty_active'],
        );
        expect(assetOnlyRank[0].shareRatio, closeTo(0.5, 1e-12));
        expect(assetOnlyRank[1].shareRatio, closeTo(0.4, 1e-12));
        expect(assetOnlyRank[2].shareRatio, closeTo(0.1, 1e-12));
        expect(assetOnlyRank[3].shareRatio, 0.0);

        final liabRank = engine.buildAccountRanking(
          dateKey: '2026-12-10',
          scope: TrendMetric.totalLiability,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(liabRank.map((e) => e.accountId).toList(), ['cc1', 'cc2']);
        expect(liabRank[0].shareRatio, closeTo(0.75, 1e-12));
        expect(liabRank[1].shareRatio, closeTo(0.25, 1e-12));

        // All-zero active asset accounts yield 0.0 shareRatio without NaN.
        final zeroAssetRank = engine.buildAccountRanking(
          dateKey: '2026-12-10',
          scope: TrendMetric.totalAsset,
          accounts: [
            _account(id: 'cash', name: '现金', category: AssetCategory.liquid),
          ],
          snapshots: const [],
        );
        expect(zeroAssetRank.length, 1);
        expect(zeroAssetRank.first.balanceCents, 0);
        expect(zeroAssetRank.first.shareRatio, 0.0);
      },
    );

    test(
      'multi-year indexed carry-forward scan stays fast and accurate',
      () {
        final accounts = List.generate(
          10,
          (i) => _account(
            id: 'acc_$i',
            name: '账户$i',
            category: i < 6
                ? AssetCategory.liquid
                : (i < 8 ? AssetCategory.investment : AssetCategory.liability),
            sortOrder: i,
          ),
        );
        final snapshots = <BalanceSnapshotRow>[];
        for (var i = 0; i < 10; i++) {
          for (var m = 1; m <= 36; m++) {
            final year = 2024 + ((m - 1) ~/ 12);
            final month = ((m - 1) % 12) + 1;
            final date =
                '$year-${month.toString().padLeft(2, '0')}-15';
            snapshots.add(
              _snapshot(
                accountId: 'acc_$i',
                date: date,
                cents: (i + 1) * 10000 + m * 1000,
              ),
            );
          }
        }

        final series = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-12-31',
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(series.first.dateKey, '2024-01-15');
        expect(series.last.dateKey, '2026-12-31');
        // 36 monthly endpoints + earliest Jan 15 2024 = 37 points.
        expect(series.length, 37);
      },
    );

    test(
      'accounts with includeInTotal=false are uniformly excluded from valuation, trend, evolution, and ranking',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(
            id: 'hidden_loan',
            name: '借出款',
            category: AssetCategory.liquid,
            includeInTotal: false,
          ),
          _account(
            id: 'hidden_debt',
            name: '免息分期',
            category: AssetCategory.liability,
            includeInTotal: false,
          ),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-11-30', cents: 100000),
          _snapshot(accountId: 'hidden_loan', date: '2026-11-30', cents: 500000),
          _snapshot(accountId: 'hidden_debt', date: '2026-11-30', cents: 200000),
        ];

        final val = engine.evaluateOn(
          '2026-12-10',
          accounts,
          snapshots,
        );
        expect(val.totalLiquidCents, 100000);
        expect(val.totalAssetCents, 100000);
        expect(val.totalLiabilityCents, 0);
        expect(val.netWorthCents, 100000);

        final trend = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(trend.every((p) => p.valueCents == 100000), isTrue);

        final evo = engine.buildMonthlyCategoryEvolution(
          todayKey: '2026-12-10',
          maxMonths: 12,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(evo.last.liquidCents, 100000);
        expect(evo.last.liabilityCents, 0);

        final rank = engine.buildAccountRanking(
          dateKey: '2026-12-10',
          scope: TrendMetric.netWorth,
          accounts: accounts,
          snapshots: snapshots,
        );
        expect(rank.map((e) => e.accountId).toList(), ['cmb']);

        // When includeExcluded=true, excluded accounts are included everywhere.
        final valWithExcluded = engine.evaluateOn(
          '2026-12-10',
          accounts,
          snapshots,
          includeExcluded: true,
        );
        expect(valWithExcluded.totalLiquidCents, 600000);
        expect(valWithExcluded.totalLiabilityCents, 200000);
        expect(valWithExcluded.netWorthCents, 400000);

        final trendWithExcluded = engine.buildTrendSeries(
          metric: TrendMetric.netWorth,
          range: TrendRange.all,
          todayKey: '2026-12-10',
          accounts: accounts,
          snapshots: snapshots,
          includeExcluded: true,
        );
        expect(trendWithExcluded.every((p) => p.valueCents == 400000), isTrue);

        final evoWithExcluded = engine.buildMonthlyCategoryEvolution(
          todayKey: '2026-12-10',
          maxMonths: 12,
          accounts: accounts,
          snapshots: snapshots,
          includeExcluded: true,
        );
        expect(evoWithExcluded.last.liquidCents, 600000);
        expect(evoWithExcluded.last.liabilityCents, 200000);

        final rankWithExcluded = engine.buildAccountRanking(
          dateKey: '2026-12-10',
          scope: TrendMetric.netWorth,
          accounts: accounts,
          snapshots: snapshots,
          includeExcluded: true,
        );
        expect(
          rankWithExcluded.map((e) => e.accountId).toList(),
          ['hidden_loan', 'hidden_debt', 'cmb'],
        );
        expect(rankWithExcluded.first.includeInTotal, isFalse);
        expect(rankWithExcluded.last.includeInTotal, isTrue);
      },
    );

    test(
      'computeRecentComparison computes since-last-record and month-start deltas, excludes future dates & excluded accounts, and handles first-month fallback',
      () {
        final accounts = [
          _account(id: 'cash', name: '现金', category: AssetCategory.liquid),
          _account(
            id: 'fund',
            name: '基金',
            category: AssetCategory.investment,
            includeInTotal: false,
          ),
        ];

        // 0 or 1 snapshot date -> empty comparison.
        expect(
          engine
              .computeRecentComparison(
                accounts: accounts,
                snapshots: const [],
                todayKey: '2026-12-23',
              )
              .isEmpty,
          isTrue,
        );
        expect(
          engine
              .computeRecentComparison(
                accounts: accounts,
                snapshots: [
                  _snapshot(accountId: 'cash', date: '2026-12-23', cents: 10000),
                ],
                todayKey: '2026-12-23',
              )
              .isEmpty,
          isTrue,
        );

        // Multi-month snapshots + excluded fund + future row ignored.
        final snapshots = [
          _snapshot(accountId: 'cash', date: '2026-11-30', cents: 200000), // 2,000
          _snapshot(accountId: 'fund', date: '2026-11-30', cents: 1000000), // 10,000 (excluded)
          _snapshot(accountId: 'cash', date: '2026-12-18', cents: 119200), // 1,192
          _snapshot(accountId: 'cash', date: '2026-12-23', cents: 85000), // 850
          _snapshot(accountId: 'fund', date: '2026-12-23', cents: 1200000), // 12,000 (excluded)
          _snapshot(accountId: 'cash', date: '2026-12-28', cents: 999999), // future ignored
        ];

        final comp = engine.computeRecentComparison(
          accounts: accounts,
          snapshots: snapshots,
          todayKey: '2026-12-23',
        );
        expect(comp.latestDateKey, '2026-12-23');
        expect(comp.sinceLastRecord?.startRefDate, '2026-12-18');
        expect(comp.sinceLastRecord?.endRefDate, '2026-12-23');
        expect(comp.sinceLastRecord?.elapsedDays, 5);
        expect(comp.sinceLastRecord?.deltaCents, -34200); // -342.00
        expect(comp.sinceLastRecord?.dailyAverageDeltaCents, -6840); // -68.40

        expect(comp.sinceMonthStart?.startRefDate, '2026-11-30');
        expect(comp.sinceMonthStart?.elapsedDays, 23);
        expect(comp.sinceMonthStart?.deltaCents, -115000); // -1,150.00
        expect(comp.sinceMonthStart?.dailyAverageDeltaCents, -5000); // -50.00
        expect(comp.sinceMonthStart?.isFirstMonthFallback, isFalse);

        // includeExcluded=true includes fund (+2,000).
        final compIncl = engine.computeRecentComparison(
          accounts: accounts,
          snapshots: snapshots,
          todayKey: '2026-12-23',
          includeExcluded: true,
        );
        expect(compIncl.sinceMonthStart?.deltaCents, 85000); // +850.00

        // First-month fallback when earliest snapshot is mid-month.
        final firstMonth = engine.computeRecentComparison(
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cash', date: '2026-12-10', cents: 100000),
            _snapshot(accountId: 'cash', date: '2026-12-15', cents: 90000),
          ],
          todayKey: '2026-12-23',
        );
        expect(firstMonth.sinceMonthStart?.isFirstMonthFallback, isTrue);
        expect(firstMonth.sinceMonthStart?.startRefDate, '2026-12-10');
        expect(firstMonth.sinceMonthStart?.elapsedDays, 5);
        expect(firstMonth.sinceMonthStart?.deltaCents, -10000);
        expect(firstMonth.sinceMonthStart?.dailyAverageDeltaCents, -2000);
      },
    );

    test(
      'computeRecentComparison supports liquidOnly, periodStartDate, and dated income exclusions strictly inside (startRef, endRef]',
      () {
        final accounts = [
          _account(id: 'cash', name: '现金', category: AssetCategory.liquid),
          _account(
            id: 'card',
            name: '信用卡',
            category: AssetCategory.liability,
          ),
          _account(
            id: 'fund',
            name: '基金',
            category: AssetCategory.investment,
          ),
        ];
        final snapshots = [
          _snapshot(accountId: 'cash', date: '2026-12-16', cents: 500000),
          _snapshot(accountId: 'fund', date: '2026-12-16', cents: 500000),
          // Dec 17 payday +1,000,000, spend 20,000 -> cash 1,480,000; fund jumps wildly.
          _snapshot(accountId: 'cash', date: '2026-12-17', cents: 1480000),
          _snapshot(accountId: 'card', date: '2026-12-17', cents: 0),
          _snapshot(accountId: 'fund', date: '2026-12-17', cents: 900000),
          // Fund-only snapshot on 12-20 must NOT affect liquidOnly dates or deltas.
          _snapshot(accountId: 'fund', date: '2026-12-20', cents: 200000),
          // Dec 22 friend transfer +50,000 (excluded), spend 30,000 on card -> cash 1,530,000, card 30,000 -> liquidNet 1,500,000
          _snapshot(accountId: 'cash', date: '2026-12-22', cents: 1530000),
          _snapshot(accountId: 'card', date: '2026-12-22', cents: 30000),
        ];
        final adjustments = [
          // On 12-16 (== startRef) -> excluded from (12-16, 12-22]
          const CycleAdjustmentRow(
            id: 'adj-pre',
            cycleKey: '2026-11',
            recordDate: '2026-12-16',
            type: 'other_inflow',
            amountCents: 99999,
            createdAt: '2026-12-16T08:00:00.000000Z',
          ),
          const CycleAdjustmentRow(
            id: 'adj-sal',
            cycleKey: '2026-12',
            recordDate: '2026-12-17',
            type: 'salary',
            amountCents: 1000000,
            createdAt: '2026-12-17T08:00:00.000000Z',
          ),
          const CycleAdjustmentRow(
            id: 'adj-friend',
            cycleKey: '2026-12',
            recordDate: '2026-12-22',
            type: 'other_inflow',
            amountCents: 50000,
            createdAt: '2026-12-22T08:00:00.000000Z',
          ),
        ];

        final comp = engine.computeRecentComparison(
          accounts: accounts,
          snapshots: snapshots,
          todayKey: '2026-12-25',
          liquidOnly: true,
          periodStartDate: '2026-12-17',
          adjustments: adjustments,
        );
        expect(comp.isCycleScoped, isTrue);
        expect(comp.isLiquidOnly, isTrue);
        expect(comp.latestDateKey, '2026-12-22');

        // Since last record (12-17 -> 12-22, 5 days): raw +20,000, excluded +50,000 -> real delta -30,000 (spending 30,000)
        expect(comp.sinceLastRecord?.startRefDate, '2026-12-17');
        expect(comp.sinceLastRecord?.endRefDate, '2026-12-22');
        expect(comp.sinceLastRecord?.elapsedDays, 5);
        expect(comp.sinceLastRecord?.excludedInflowCents, 50000);
        expect(comp.sinceLastRecord?.deltaCents, -30000);
        expect(comp.sinceLastRecord?.spendingCents, 30000);
        expect(comp.sinceLastRecord?.dailyAverageDeltaCents, -6000);

        // Since cycle start (12-16 -> 12-22, 6 days): raw +1,000,000, excluded +1,050,000 -> real delta -50,000 (spending 50,000)
        expect(comp.sincePeriodStart?.startRefDate, '2026-12-16');
        expect(comp.sincePeriodStart?.endRefDate, '2026-12-22');
        expect(comp.sincePeriodStart?.elapsedDays, 6);
        expect(comp.sincePeriodStart?.excludedInflowCents, 1050000);
        expect(comp.sincePeriodStart?.deltaCents, -50000);
        expect(comp.sincePeriodStart?.spendingCents, 50000);
        expect(comp.sincePeriodStart?.isFirstMonthFallback, isFalse);

        // First-ever cycle with only 1 snapshot inside and none before -> sincePeriodStart is null.
        final singleInCycle = engine.computeRecentComparison(
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cash', date: '2026-12-22', cents: 1500000),
          ],
          todayKey: '2026-12-25',
          liquidOnly: true,
          periodStartDate: '2026-12-17',
          adjustments: adjustments,
        );
        expect(singleInCycle.sincePeriodStart, isNull);
        expect(singleInCycle.sinceLastRecord, isNull);
      },
    );
  });
}
