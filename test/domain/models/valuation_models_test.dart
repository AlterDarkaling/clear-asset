import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:flutter_test/flutter_test.dart';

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
    test('PortfolioValuation supports value equality and null debtRatio sentinel', () {
      const a = PortfolioValuation(
        dateKey: '2026-12-12',
        totalLiquidCents: 0,
        totalInvestmentCents: 0,
        totalAssetCents: 0,
        totalLiabilityCents: 200000,
        netWorthCents: -200000,
        liquidNetWorthCents: -200000,
        debtRatio: null,
      );
      const b = PortfolioValuation(
        dateKey: '2026-12-12',
        totalLiquidCents: 0,
        totalInvestmentCents: 0,
        totalAssetCents: 0,
        totalLiabilityCents: 200000,
        netWorthCents: -200000,
        liquidNetWorthCents: -200000,
        debtRatio: null,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.debtRatio, isNull);
    });

    test('TrendPoint, MonthlyCategoryStackPoint, and ranking/delta models support equality', () {
      const point = TrendPoint(
        dateKey: '2026-12-12',
        valueCents: 4268050,
        deltaFromPreviousCents: 184020,
      );
      expect(
        point,
        equals(
          const TrendPoint(
            dateKey: '2026-12-12',
            valueCents: 4268050,
            deltaFromPreviousCents: 184020,
          ),
        ),
      );

      const stack = MonthlyCategoryStackPoint(
        monthKey: '2026-12',
        liquidCents: 3120050,
        investmentCents: 1400000,
      );
      expect(stack.liquidCents + stack.investmentCents, 4520050);

      const rank = AccountBalanceRankItem(
        accountId: 'acc-1',
        accountName: '招商银行',
        category: AssetCategory.liquid,
        iconKey: 'cmb',
        accentColor: 0xFFE11D48,
        balanceCents: 1845050,
        shareRatio: 0.4082,
      );
      expect(rank.category, AssetCategory.liquid);

      const delta = AccountDeltaItem(
        accountId: 'acc-1',
        accountName: '招商银行',
        category: AssetCategory.liquid,
        iconKey: 'cmb',
        accentColor: 0xFFE11D48,
        startCents: 1525050,
        endCents: 1845050,
        deltaCents: 320000,
      );

      const summaryA = MonthlySummary(
        year: 2026,
        month: 12,
        startRefDate: '2026-11-30',
        endRefDate: '2026-12-12',
        endNetWorthCents: 4268050,
        netChangeCents: 320000,
        netChangeRatio: 0.081,
        peakNetWorthCents: 4300000,
        peakDateKey: '2026-12-10',
        troughNetWorthCents: 3948050,
        troughDateKey: '2026-12-01',
        endDebtRatio: 0.055,
        debtRatioDelta: -0.01,
        accountDeltas: [delta],
        isFirstMonthFallback: false,
      );
      const summaryB = MonthlySummary(
        year: 2026,
        month: 12,
        startRefDate: '2026-11-30',
        endRefDate: '2026-12-12',
        endNetWorthCents: 4268050,
        netChangeCents: 320000,
        netChangeRatio: 0.081,
        peakNetWorthCents: 4300000,
        peakDateKey: '2026-12-10',
        troughNetWorthCents: 3948050,
        troughDateKey: '2026-12-01',
        endDebtRatio: 0.055,
        debtRatioDelta: -0.01,
        accountDeltas: [delta],
        isFirstMonthFallback: false,
      );
      expect(summaryA, equals(summaryB));
      expect(summaryA.hashCode, equals(summaryB.hashCode));

      const report = PayCycleReport(
        cycleKey: '2026-12',
        startDate: '2026-12-10',
        endDate: '2027-01-09',
        startRefDate: '2026-12-09',
        endRefDate: '2027-01-09',
        isManualOverride: false,
        isFirstCycleFallback: false,
        startLiquidNetCents: 1000000,
        endLiquidNetCents: 1400000,
        liquidNetDeltaCents: 400000,
        totalSalaryCents: 800000,
        totalOtherInflowCents: 0,
        totalToInvestmentCents: 0,
        totalFromInvestmentCents: 0,
        netExternalInflowCents: 800000,
        estimatedSpendingCents: 400000,
        dailyAverageCents: 12903,
        savingsRate: 0.5,
        hasNegativeSpendingWarning: false,
        hasConfirmedSalary: true,
      );
      expect(report.estimatedSpendingCents, 400000);
      expect(report.savingsRate, 0.5);
    });
  });
}
