import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:flutter_test/flutter_test.dart';

PortfolioValuation _makeValuation({
  String dateKey = '2026-12-12',
  int totalLiabilityCents = 200000,
  double? debtRatio,
}) {
  return PortfolioValuation(
    dateKey: dateKey,
    totalLiquidCents: 0,
    totalInvestmentCents: 0,
    totalAssetCents: 0,
    totalLiabilityCents: totalLiabilityCents,
    netWorthCents: -totalLiabilityCents,
    liquidNetWorthCents: -totalLiabilityCents,
    debtRatio: debtRatio,
  );
}

TrendPoint _makeTrendPoint({
  String dateKey = '2026-12-12',
  int valueCents = 4268050,
  int? deltaFromPreviousCents = 184020,
}) {
  return TrendPoint(
    dateKey: dateKey,
    valueCents: valueCents,
    deltaFromPreviousCents: deltaFromPreviousCents,
  );
}

MonthlyCategoryStackPoint _makeStackPoint({
  String monthKey = '2026-12',
  int liquidCents = 3120050,
  int investmentCents = 1400000,
}) {
  return MonthlyCategoryStackPoint(
    monthKey: monthKey,
    liquidCents: liquidCents,
    investmentCents: investmentCents,
  );
}

AccountBalanceRankItem _makeRankItem({
  String accountId = 'acc-1',
  int balanceCents = 1845050,
  double shareRatio = 0.4082,
}) {
  return AccountBalanceRankItem(
    accountId: accountId,
    accountName: '招商银行',
    category: AssetCategory.liquid,
    iconKey: 'cmb',
    accentColor: 0xFFE11D48,
    balanceCents: balanceCents,
    shareRatio: shareRatio,
  );
}

AccountDeltaItem _makeDeltaItem({
  String accountId = 'acc-1',
  int deltaCents = 320000,
}) {
  return AccountDeltaItem(
    accountId: accountId,
    accountName: '招商银行',
    category: AssetCategory.liquid,
    iconKey: 'cmb',
    accentColor: 0xFFE11D48,
    startCents: 1525050,
    endCents: 1525050 + deltaCents,
    deltaCents: deltaCents,
  );
}

MonthlySummary _makeMonthlySummary({
  int netChangeCents = 320000,
  List<AccountDeltaItem>? accountDeltas,
}) {
  return MonthlySummary(
    year: 2026,
    month: 12,
    startRefDate: '2026-11-30',
    endRefDate: '2026-12-12',
    endNetWorthCents: 4268050,
    netChangeCents: netChangeCents,
    netChangeRatio: 0.081,
    peakNetWorthCents: 4300000,
    peakDateKey: '2026-12-10',
    troughNetWorthCents: 3948050,
    troughDateKey: '2026-12-01',
    endDebtRatio: 0.055,
    debtRatioDelta: -0.01,
    accountDeltas: accountDeltas ?? <AccountDeltaItem>[_makeDeltaItem()],
    isFirstMonthFallback: false,
  );
}

PayCycleReport _makePayCycleReport({
  int estimatedSpendingCents = 400000,
  double? savingsRate = 0.5,
  bool hasConfirmedSalary = true,
}) {
  return PayCycleReport(
    cycleKey: '2026-12',
    startDate: '2026-12-10',
    endDate: '2027-01-09',
    startRefDate: '2026-12-09',
    endRefDate: '2027-01-09',
    carriedFromDate: '2026-12-09',
    dataStatus: PayCycleDataStatus.ready,
    isInProgress: false,
    elapsedDays: 31,
    remainingDays: 0,
    isManualOverride: false,
    isFirstCycleFallback: false,
    startLiquidNetCents: 1000000,
    endLiquidNetCents: 1400000,
    liquidNetDeltaCents: 400000,
    totalSalaryCents: 800000,
    totalOtherInflowCents: 0,
    totalToInvestmentCents: 0,
    totalFromInvestmentCents: 0,
    netExcludedInflowCents: 800000,
    estimatedSpendingCents: estimatedSpendingCents,
    dailyAverageCents: 12903,
    savingsRate: savingsRate,
    hasNegativeSpendingWarning: false,
    hasConfirmedSalary: hasConfirmedSalary,
  );
}

void main() {
  group('AssetCategory', () {
    test('round-trips storageValue and exposes Chinese display names', () {
      expect(AssetCategory.liquid.storageValue, 'liquid');
      expect(AssetCategory.liquid.displayName, '流动资金');
      expect(AssetCategory.investment.storageValue, 'investment');
      expect(AssetCategory.investment.displayName, '投资理财');
      expect(AssetCategory.liability.storageValue, 'liability');
      expect(AssetCategory.liability.displayName, '负债');

      for (final category in AssetCategory.values) {
        expect(AssetCategory.fromStorage(category.storageValue), category);
      }
      expect(() => AssetCategory.fromStorage('unknown'), throwsArgumentError);
    });
  });

  group('AdjustmentType', () {
    test('round-trips storageValue and exposes display names', () {
      expect(AdjustmentType.salary.storageValue, 'salary');
      expect(AdjustmentType.otherInflow.storageValue, 'other_inflow');
      expect(AdjustmentType.toInvestment.storageValue, 'to_investment');
      expect(AdjustmentType.fromInvestment.storageValue, 'from_investment');

      for (final type in AdjustmentType.values) {
        expect(AdjustmentType.fromStorage(type.storageValue), type);
        expect(type.displayName, isNotEmpty);
      }
      expect(() => AdjustmentType.fromStorage('invalid'), throwsArgumentError);
    });
  });

  group('GainLossColorScheme', () {
    test('round-trips storageValue', () {
      expect(GainLossColorScheme.greenUpRedDown.storageValue, 'green_up_red_down');
      expect(GainLossColorScheme.redUpGreenDown.storageValue, 'red_up_green_down');

      for (final scheme in GainLossColorScheme.values) {
        expect(GainLossColorScheme.fromStorage(scheme.storageValue), scheme);
      }
      expect(
        () => GainLossColorScheme.fromStorage('other'),
        throwsArgumentError,
      );
    });
  });

  group('Immutable valuation domain models', () {
    test('PortfolioValuation value equality, hashCode, and inequality', () {
      final a = _makeValuation(debtRatio: null);
      final b = _makeValuation(debtRatio: null);
      final different = _makeValuation(totalLiabilityCents: 300000);

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.debtRatio, isNull);
      expect(a, isNot(equals(different)));
    });

    test('TrendPoint value equality, hashCode, and inequality', () {
      final a = _makeTrendPoint();
      final b = _makeTrendPoint();
      final different = _makeTrendPoint(deltaFromPreviousCents: null);

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(different)));
    });

    test('MonthlyCategoryStackPoint value equality, hashCode, and inequality', () {
      final a = _makeStackPoint();
      final b = _makeStackPoint();
      final different = _makeStackPoint(investmentCents: 1500000);

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.liquidCents + a.investmentCents, 4520050);
      expect(a, isNot(equals(different)));
    });

    test('AccountBalanceRankItem value equality, hashCode, and inequality', () {
      final a = _makeRankItem();
      final b = _makeRankItem();
      final different = _makeRankItem(balanceCents: 1000000);

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.category, AssetCategory.liquid);
      expect(a, isNot(equals(different)));
    });

    test('AccountDeltaItem value equality, hashCode, and inequality', () {
      final a = _makeDeltaItem();
      final b = _makeDeltaItem();
      final different = _makeDeltaItem(deltaCents: -86000);

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(different)));
    });

    test('MonthlySummary value equality, hashCode, and deep list comparison', () {
      final deltasA = <AccountDeltaItem>[_makeDeltaItem()];
      final deltasB = <AccountDeltaItem>[_makeDeltaItem()];
      final summaryA = _makeMonthlySummary(accountDeltas: deltasA);
      final summaryB = _makeMonthlySummary(accountDeltas: deltasB);
      final differentField = _makeMonthlySummary(netChangeCents: 100000);
      final differentElement = _makeMonthlySummary(
        accountDeltas: <AccountDeltaItem>[_makeDeltaItem(deltaCents: 99999)],
      );
      final differentLength = _makeMonthlySummary(
        accountDeltas: <AccountDeltaItem>[],
      );

      expect(identical(deltasA, deltasB), isFalse);
      expect(identical(summaryA, summaryB), isFalse);
      expect(summaryA, equals(summaryB));
      expect(summaryA.hashCode, equals(summaryB.hashCode));
      expect(summaryA, isNot(equals(differentField)));
      expect(summaryA, isNot(equals(differentElement)));
      expect(summaryA, isNot(equals(differentLength)));
    });

    test('PayCycleReport value equality, hashCode, and inequality', () {
      final a = _makePayCycleReport();
      final b = _makePayCycleReport();
      final differentSpending = _makePayCycleReport(
        estimatedSpendingCents: 500000,
      );
      final differentSalaryFlag = _makePayCycleReport(
        hasConfirmedSalary: false,
      );

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.estimatedSpendingCents, 400000);
      expect(a.savingsRate, 0.5);
      expect(a, isNot(equals(differentSpending)));
      expect(a, isNot(equals(differentSalaryFlag)));
    });
  });
}
