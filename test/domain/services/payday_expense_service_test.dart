import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/payday_expense_service.dart';
import 'package:drift/native.dart';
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

CycleAdjustmentRow _adjustment({
  required String id,
  String? cycleKey,
  required String recordDate,
  required AdjustmentType type,
  required int cents,
  String? label,
}) {
  return CycleAdjustmentRow(
    id: id,
    cycleKey: cycleKey,
    recordDate: recordDate,
    type: type.storageValue,
    amountCents: cents,
    label: label,
    createdAt: '${recordDate}T08:00:00.000000Z',
  );
}

void main() {
  const service = PaydayExpenseService();

  group('PaydayExpenseService.evaluateCycle', () {
    test(
      'dated income exclusion: Dec 16 liquidNet=500000, Dec 17 salary=1000000 + spend 20000 -> Day 1 spending=20000; Dec 22 friend transfer=50000 + spend 160000 -> total spending=180000',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-12-16', cents: 500000),
          _snapshot(accountId: 'cmb', date: '2026-12-17', cents: 1480000),
          _snapshot(accountId: 'cmb', date: '2026-12-25', cents: 1370000),
        ];
        final adjustments = [
          // Boundary: 12-16 belongs to previous cycle and MUST be excluded from (12-16, endRef].
          _adjustment(
            id: 'adj-prev',
            cycleKey: '2026-11',
            recordDate: '2026-12-16',
            type: AdjustmentType.otherInflow,
            cents: 999999,
          ),
          _adjustment(
            id: 'adj-sal',
            cycleKey: '2026-12',
            recordDate: '2026-12-17',
            type: AdjustmentType.salary,
            cents: 1000000,
            label: '实发工资',
          ),
          _adjustment(
            id: 'adj-friend',
            recordDate: '2026-12-22',
            type: AdjustmentType.otherInflow,
            cents: 50000,
            label: '朋友转账',
          ),
        ];
        const cycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-17',
          endDate: '2027-01-16',
          isManualOverride: false,
        );

        // Day 1 (12-17): immediately ready with pre-cycle 12-16 anchor!
        final day1 = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-17',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );
        expect(day1.dataStatus, PayCycleDataStatus.ready);
        expect(day1.isInProgress, isTrue);
        expect(day1.remainingDays, 31);
        expect(day1.startRefDate, '2026-12-16');
        expect(day1.endRefDate, '2026-12-17');
        expect(day1.carriedFromDate, '2026-12-16');
        expect(day1.isStartCarriedForward, isFalse);
        expect(day1.elapsedDays, 1);
        expect(day1.netExcludedInflowCents, 1000000);
        expect(day1.estimatedSpendingCents, 20000);
        expect(day1.dailyAverageCents, 20000);
        expect(day1.savingsRate, closeTo(0.98, 1e-12));

        // On 12-26 with latest snapshot on 12-25: endRefDate stays 12-25 (9 days, not 10).
        final dec26 = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-26',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );
        expect(dec26.endRefDate, '2026-12-25');
        expect(dec26.elapsedDays, 9);
        expect(dec26.netExcludedInflowCents, 1050000);
        expect(dec26.estimatedSpendingCents, 180000);
        expect(dec26.dailyAverageCents, 20000);
        expect(dec26.savingsRate, closeTo((1050000 - 180000) / 1050000, 1e-12));
        expect(dec26.hasNegativeSpendingWarning, isFalse);
        expect(dec26.hasConfirmedSalary, isTrue);
      },
    );

    test('excludes investment account gains/losses from estimatedSpending', () {
      final accounts = [
        _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        _account(id: 'fund', name: '指数基金', category: AssetCategory.investment),
      ];
      final snapshotsGain = [
        _snapshot(accountId: 'cmb', date: '2026-12-09', cents: 1000000),
        _snapshot(accountId: 'fund', date: '2026-12-09', cents: 500000),
        _snapshot(accountId: 'cmb', date: '2027-01-09', cents: 1400000),
        _snapshot(accountId: 'fund', date: '2027-01-09', cents: 950000),
      ];
      final snapshotsLoss = [
        _snapshot(accountId: 'cmb', date: '2026-12-09', cents: 1000000),
        _snapshot(accountId: 'fund', date: '2026-12-09', cents: 500000),
        _snapshot(accountId: 'cmb', date: '2027-01-09', cents: 1400000),
        _snapshot(accountId: 'fund', date: '2027-01-09', cents: 120000),
      ];
      final adjustments = [
        _adjustment(
          id: 'adj-sal',
          cycleKey: '2026-12',
          recordDate: '2026-12-10',
          type: AdjustmentType.salary,
          cents: 800000,
        ),
      ];
      const cycle = PayCycleRow(
        cycleKey: '2026-12',
        startDate: '2026-12-10',
        endDate: '2027-01-09',
        isManualOverride: false,
      );

      final reportGain = service.evaluateCycle(
        cycle: cycle,
        todayKey: '2027-01-09',
        accounts: accounts,
        snapshots: snapshotsGain,
        adjustments: adjustments,
      );
      final reportLoss = service.evaluateCycle(
        cycle: cycle,
        todayKey: '2027-01-09',
        accounts: accounts,
        snapshots: snapshotsLoss,
        adjustments: adjustments,
      );

      expect(reportGain.estimatedSpendingCents, 400000);
      expect(reportLoss.estimatedSpendingCents, 400000);
      expect(reportGain.liquidNetDeltaCents, 400000);
      expect(reportLoss.liquidNetDeltaCents, 400000);
    });

    test(
      'credit card closed loop: spending 200000 on credit card increases estimatedSpending by 200000; paying off card from debit card next week adds 0',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(id: 'cc', name: '招行信用卡', category: AssetCategory.liability),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-12-09', cents: 1000000),
          _snapshot(accountId: 'cc', date: '2026-12-09', cents: 0),
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 1800000),
          _snapshot(accountId: 'cc', date: '2026-12-15', cents: 200000),
          _snapshot(accountId: 'cmb', date: '2026-12-22', cents: 1600000),
          _snapshot(accountId: 'cc', date: '2026-12-22', cents: 0),
        ];
        final adjustments = [
          _adjustment(
            id: 'adj-sal',
            cycleKey: '2026-12',
            recordDate: '2026-12-10',
            type: AdjustmentType.salary,
            cents: 800000,
          ),
        ];
        const cycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-10',
          endDate: '2027-01-09',
          isManualOverride: false,
        );

        final afterCardSpend = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-15',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );
        final afterCardPayoff = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-22',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );

        expect(afterCardSpend.estimatedSpendingCents, 200000);
        expect(afterCardPayoff.estimatedSpendingCents, 200000);
        expect(
          afterCardPayoff.estimatedSpendingCents -
              afterCardSpend.estimatedSpendingCents,
          0,
        );
      },
    );

    test(
      '4-type dated exclusions calibrate spending accurately and ignore dates outside (startRefDate, endRefDate]',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(id: 'fund', name: '沪深300', category: AssetCategory.investment),
        ];
        final snapshots = [
          // Pre-cycle balance carried forward from Dec 5 -> Dec 9
          _snapshot(accountId: 'cmb', date: '2026-12-05', cents: 1000000),
          _snapshot(accountId: 'fund', date: '2026-12-05', cents: 0),
          // +800,000 salary +100,000 bonus +50,000 redemption -300,000 to fund -250,000 spending -> 1,400,000
          _snapshot(accountId: 'cmb', date: '2027-01-09', cents: 1400000),
          _snapshot(accountId: 'fund', date: '2027-01-09', cents: 250000),
        ];
        final adjustments = [
          _adjustment(
            id: 'sal',
            recordDate: '2026-12-10',
            type: AdjustmentType.salary,
            cents: 800000,
          ),
          _adjustment(
            id: 'other',
            recordDate: '2026-12-18',
            type: AdjustmentType.otherInflow,
            cents: 100000,
            label: '报销',
          ),
          _adjustment(
            id: 'from-inv',
            recordDate: '2026-12-20',
            type: AdjustmentType.fromInvestment,
            cents: 50000,
            label: '赎回基金',
          ),
          _adjustment(
            id: 'to-inv',
            recordDate: '2026-12-25',
            type: AdjustmentType.toInvestment,
            cents: 300000,
            label: '定投基金',
          ),
          // Out-of-window adjustment on Dec 9 must be ignored.
          _adjustment(
            id: 'prev-cycle-sal',
            recordDate: '2026-12-09',
            type: AdjustmentType.salary,
            cents: 999999,
          ),
        ];
        const cycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-10',
          endDate: '2027-01-09',
          isManualOverride: false,
        );

        final report = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2027-01-09',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );

        expect(report.isStartCarriedForward, isTrue);
        expect(report.carriedFromDate, '2026-12-05');
        expect(report.totalSalaryCents, 800000);
        expect(report.totalOtherInflowCents, 100000);
        expect(report.totalFromInvestmentCents, 50000);
        expect(report.totalToInvestmentCents, 300000);
        expect(report.netExcludedInflowCents, 650000);
        expect(report.liquidNetDeltaCents, 400000);
        expect(report.estimatedSpendingCents, 250000);
        expect(report.savingsRate, closeTo(650000 / 900000, 1e-12));
        expect(report.hasNegativeSpendingWarning, isFalse);
      },
    );

    test(
      'negative estimatedSpending sets hasNegativeSpendingWarning = true when inflow is unexcluded',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-12-09', cents: 500000),
          _snapshot(accountId: 'cmb', date: '2026-12-10', cents: 1480000),
        ];
        const cycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-10',
          endDate: '2027-01-09',
          isManualOverride: false,
        );

        final report = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-12',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: const [],
        );

        expect(report.estimatedSpendingCents, -980000);
        expect(report.hasNegativeSpendingWarning, isTrue);
        expect(report.hasConfirmedSalary, isFalse);
        expect(report.savingsRate, isNull);
      },
    );

    test(
      'handles noSnapshot, first-cycle baselineOnly, first-cycle fallback ready, and caps endRefDate at latest actual snapshot date',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        ];
        const cycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-10',
          endDate: '2027-01-09',
          isManualOverride: false,
        );

        // 0 snapshots inside cycle -> noSnapshot (even if pre-cycle snapshot exists).
        final emptyReport = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-25',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-12-09', cents: 1000000),
          ],
          adjustments: const [],
        );
        expect(emptyReport.dataStatus, PayCycleDataStatus.noSnapshot);
        expect(emptyReport.startRefDate, isNull);
        expect(emptyReport.endRefDate, isNull);
        expect(emptyReport.elapsedDays, 0);

        // First-ever user with 1 snapshot inside cycle -> baselineOnly.
        final singleReport = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-25',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-12-15', cents: 1500000),
          ],
          adjustments: const [],
        );
        expect(singleReport.dataStatus, PayCycleDataStatus.baselineOnly);
        expect(singleReport.isFirstCycleFallback, isTrue);
        expect(singleReport.startRefDate, '2026-12-15');
        expect(singleReport.endRefDate, '2026-12-15');
        expect(singleReport.startLiquidNetCents, 1500000);

        // First-ever user with 2 snapshots (12-15 & 12-20), evaluated on 12-25:
        // endRefDate MUST stay 12-20 (5 days), and exclusion on 12-15 (== startRef) is NOT double-counted.
        final fallbackReady = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-12-25',
          accounts: accounts,
          snapshots: [
            _snapshot(accountId: 'cmb', date: '2026-12-15', cents: 1500000),
            _snapshot(accountId: 'cmb', date: '2026-12-20', cents: 1200000),
          ],
          adjustments: [
            _adjustment(
              id: 'same-day-initial',
              recordDate: '2026-12-15',
              type: AdjustmentType.salary,
              cents: 800000,
            ),
            _adjustment(
              id: 'mid-transfer',
              recordDate: '2026-12-18',
              type: AdjustmentType.otherInflow,
              cents: 50000,
            ),
          ],
        );
        expect(fallbackReady.dataStatus, PayCycleDataStatus.ready);
        expect(fallbackReady.isFirstCycleFallback, isTrue);
        expect(fallbackReady.startRefDate, '2026-12-15');
        expect(fallbackReady.endRefDate, '2026-12-20');
        expect(fallbackReady.elapsedDays, 5);
        expect(fallbackReady.netExcludedInflowCents, 50000);
        expect(fallbackReady.estimatedSpendingCents, 350000);
        expect(fallbackReady.dailyAverageCents, 70000);
      },
    );

    test('rejects evaluating a future cycle before cycle.startDate', () {
      const cycle = PayCycleRow(
        cycleKey: '2027-02',
        startDate: '2027-02-10',
        endDate: '2027-03-09',
        isManualOverride: false,
      );

      expect(
        () => service.evaluateCycle(
          cycle: cycle,
          todayKey: '2027-02-09',
          accounts: const [],
          snapshots: const [],
          adjustments: const [],
        ),
        throwsArgumentError,
      );
    });

    test(
      'rejects inverted cycle dates and propagates isManualOverride flag',
      () {
        const invertedCycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2027-01-10',
          endDate: '2027-01-09',
          isManualOverride: false,
        );

        expect(
          () => service.evaluateCycle(
            cycle: invertedCycle,
            todayKey: '2027-01-15',
            accounts: const [],
            snapshots: const [],
            adjustments: const [],
          ),
          throwsArgumentError,
        );

        const overriddenCycle = PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-08',
          endDate: '2027-01-09',
          isManualOverride: true,
        );
        final report = service.evaluateCycle(
          cycle: overriddenCycle,
          todayKey: '2027-01-09',
          accounts: const [],
          snapshots: const [],
          adjustments: const [],
        );
        expect(report.isManualOverride, isTrue);
      },
    );
  });

  group('PaydayExpenseService weekend shift & cycle persistence', () {
    late AppDatabase db;
    late PayCycleRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = PayCycleRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'weekend shift: paydayRule=10 on Sat shifts to Fri; paydayRule=last_day handles leap year Feb 2028 (29th) & non-leap Feb 2026 (28th Sat -> 27th Fri); paydayRule=1 on Sun crosses month boundary cleanly and adjacent cycle endDate stitches to startDate - 1d',
      () async {
        // 1) paydayRule = 10 on Saturday shifts to Friday.
        // 2026-01-10 is Saturday -> 2026-01-09 (Friday).
        // 2026-10-10 is Saturday -> 2026-10-09 (Friday).
        // 2027-01-10 is Sunday -> 2027-01-08 (Friday).
        const rule10Shift = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 10,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );
        expect(
          service.computeScheduledStartDate(
            year: 2026,
            month: 1,
            config: rule10Shift,
          ),
          '2026-01-09',
        );
        expect(
          service.computeScheduledStartDate(
            year: 2026,
            month: 10,
            config: rule10Shift,
          ),
          '2026-10-09',
        );
        expect(
          service.computeScheduledStartDate(
            year: 2027,
            month: 1,
            config: rule10Shift,
          ),
          '2027-01-08',
        );

        // Disabled weekend shift keeps Saturday as-is.
        const rule10NoShift = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 10,
          isLastDay: false,
          shiftWeekendToFriday: false,
        );
        expect(
          service.computeScheduledStartDate(
            year: 2026,
            month: 1,
            config: rule10NoShift,
          ),
          '2026-01-10',
        );

        // 2) paydayRule = last_day:
        // Feb 2028 (leap year): 2028-02-29 is Tuesday -> 2028-02-29.
        // Feb 2026 (non-leap): 2026-02-28 is Saturday -> 2026-02-27 (Friday).
        const lastDayShift = PaydayConfig(
          paydayEnabled: true,
          isLastDay: true,
          shiftWeekendToFriday: true,
        );
        expect(
          service.computeScheduledStartDate(
            year: 2028,
            month: 2,
            config: lastDayShift,
          ),
          '2028-02-29',
        );
        expect(
          service.computeScheduledStartDate(
            year: 2026,
            month: 2,
            config: lastDayShift,
          ),
          '2026-02-27',
        );

        // 3) paydayRule = 1 on Sunday crosses month boundary cleanly and
        // adjacent cycle endDate stitches to next startDate - 1d.
        // 2026-01-01 is Thursday -> 2026-01-01.
        // 2026-02-01 is Sunday -> shifts to 2026-01-30 (Friday).
        // 2026-03-01 is Sunday -> shifts to 2026-02-27 (Friday).
        // 2026-04-01 is Wednesday -> 2026-04-01.
        const rule1Shift = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 1,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );

        final jan = await service.ensureCycleExists(
          cycleKey: '2026-01',
          config: rule1Shift,
          repo: repo,
        );
        final feb = await service.ensureCycleExists(
          cycleKey: '2026-02',
          config: rule1Shift,
          repo: repo,
        );
        final mar = await service.ensureCycleExists(
          cycleKey: '2026-03',
          config: rule1Shift,
          repo: repo,
        );

        expect(jan.startDate, '2026-01-01');
        expect(jan.endDate, '2026-01-29');
        expect(feb.startDate, '2026-01-30');
        expect(feb.endDate, '2026-02-26');
        expect(mar.startDate, '2026-02-27');
        expect(mar.endDate, '2026-03-31');
      },
    );

    test(
      'changing global paydayRule freezes existing persisted historical cycles',
      () async {
        const oldConfig = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 10,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );
        const newConfig = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 20,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );

        // Persist historical cycles 2026-10 and 2026-11 under old rule (10th).
        final oct = await service.ensureCycleExists(
          cycleKey: '2026-10',
          config: oldConfig,
          repo: repo,
        );
        final nov = await service.ensureCycleExists(
          cycleKey: '2026-11',
          config: oldConfig,
          repo: repo,
        );
        expect(oct.startDate, '2026-10-09');
        expect(oct.endDate, '2026-11-09');
        expect(nov.startDate, '2026-11-10');
        expect(nov.endDate, '2026-12-09');

        // Re-ensuring persisted historical cycles under newConfig returns them frozen unchanged.
        final octAfterChange = await service.ensureCycleExists(
          cycleKey: '2026-10',
          config: newConfig,
          repo: repo,
        );
        final novAfterChange = await service.ensureCycleExists(
          cycleKey: '2026-11',
          config: newConfig,
          repo: repo,
        );
        expect(octAfterChange, oct);
        expect(novAfterChange, nov);

        // New cycle 2026-12 stitches contiguously after frozen 2026-11 without mutating 2026-11,
        // and aligns its endDate to newConfig's 2027-01 startDate - 1d.
        final dec = await service.ensureCycleExists(
          cycleKey: '2026-12',
          config: newConfig,
          repo: repo,
        );
        final jan2027 = await service.ensureCycleExists(
          cycleKey: '2027-01',
          config: newConfig,
          repo: repo,
        );

        // Historical cycles in DB remain 100% frozen.
        expect(await repo.getCycle('2026-10'), oct);
        expect(await repo.getCycle('2026-11'), nov);

        expect(dec.startDate, '2026-12-10');
        expect(dec.endDate, '2027-01-19');
        expect(jan2027.startDate, '2027-01-20');
        expect(jan2027.endDate, '2027-02-18');
      },
    );

    test(
      'changing paydayRule earlier avoids overlap while freezing previous cycle, and back-generation stitches to persisted next cycle',
      () async {
        const rule20 = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 20,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );
        const rule5 = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 5,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );

        // 2026-11 under rule20: 2026-11-20 .. 2026-12-17 (Dec 20 2026 is Sun -> Dec 18).
        final nov = await service.ensureCycleExists(
          cycleKey: '2026-11',
          config: rule20,
          repo: repo,
        );
        expect(nov.startDate, '2026-11-20');
        expect(nov.endDate, '2026-12-17');

        // Moving rule earlier to 5th: 2026-12 must start 2026-12-18 (contiguous, no overlap)
        // and end 2027-01-04; frozen 2026-11 remains untouched.
        final dec = await service.ensureCycleExists(
          cycleKey: '2026-12',
          config: rule5,
          repo: repo,
        );
        expect(await repo.getCycle('2026-11'), nov);
        expect(dec.startDate, '2026-12-18');
        expect(dec.endDate, '2027-01-04');

        // Back-generating 2026-10 uses persisted 2026-11.startDate - 1d as its endDate.
        final oct = await service.ensureCycleExists(
          cycleKey: '2026-10',
          config: rule5,
          repo: repo,
        );
        expect(oct.startDate, '2026-10-05');
        expect(oct.endDate, '2026-11-19');
      },
    );

    test(
      'isLastDay -> paydayDay=1 weekend-shift collision creates 1-day bridge cycle forward and stitches subsequent cycle',
      () async {
        const lastDayShift = PaydayConfig(
          paydayEnabled: true,
          isLastDay: true,
          shiftWeekendToFriday: true,
        );
        const rule1Shift = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 1,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );

        // 2026-09 under isLastDay: 2026-09-30 (Wed) .. 2026-10-29
        // (since 2026-10-31 is Sat -> shifts to 2026-10-30).
        final sep = await service.ensureCycleExists(
          cycleKey: '2026-09',
          config: lastDayShift,
          repo: repo,
        );
        expect(sep.startDate, '2026-09-30');
        expect(sep.endDate, '2026-10-29');

        // Switching to paydayDay=1 with weekend shift:
        // 2026-11-01 (Sun) shifts to 2026-10-30 -> raw endDate for 2026-10 is 2026-10-29,
        // which precedes contiguousStart (2026-10-30). Must advance to 1-day bridge 2026-10-30..2026-10-30.
        final oct = await service.ensureCycleExists(
          cycleKey: '2026-10',
          config: rule1Shift,
          repo: repo,
        );
        expect(await repo.getCycle('2026-09'), sep);
        expect(oct.startDate, '2026-10-30');
        expect(oct.endDate, '2026-10-30');
        expect(await repo.getCycle('2026-10'), oct);

        // Subsequent 2026-11 stitches contiguously after the bridge cycle.
        final nov = await service.ensureCycleExists(
          cycleKey: '2026-11',
          config: rule1Shift,
          repo: repo,
        );
        expect(nov.startDate, '2026-10-31');
        expect(nov.endDate, '2026-11-30');
      },
    );

    test(
      'ensureCycleExists throws StateError without persisting when both frozen neighbors leave zero calendar days',
      () async {
        const rule1Shift = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 1,
          isLastDay: false,
          shiftWeekendToFriday: true,
        );

        await repo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-09',
            startDate: '2026-09-30',
            endDate: '2026-10-29',
            isManualOverride: false,
          ),
        );
        await repo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-10-30',
            endDate: '2026-11-30',
            isManualOverride: false,
          ),
        );

        await expectLater(
          service.ensureCycleExists(
            cycleKey: '2026-10',
            config: rule1Shift,
            repo: repo,
          ),
          throwsStateError,
        );
        expect(await repo.getCycle('2026-10'), isNull);
      },
    );

    test(
      'ensureCycleExists clamps startDate when back-generating before an earlier persisted nextCycle',
      () async {
        const lastDayShift = PaydayConfig(
          paydayEnabled: true,
          isLastDay: true,
          shiftWeekendToFriday: true,
        );

        await repo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-10-30',
            endDate: '2026-11-30',
            isManualOverride: false,
          ),
        );

        // Scheduled 2026-10 under isLastDay starts 2026-10-30 (> endDate 2026-10-29);
        // must clamp startDate to 2026-10-29 without crashing or overlapping.
        final backfilledOct = await service.ensureCycleExists(
          cycleKey: '2026-10',
          config: lastDayShift,
          repo: repo,
        );
        expect(backfilledOct.startDate, '2026-10-29');
        expect(backfilledOct.endDate, '2026-10-29');
        expect(await repo.getCycle('2026-10'), backfilledOct);
      },
    );

    test('validates cycleKey format and PaydayConfig bounds', () async {
      const invalidConfig = PaydayConfig(
        paydayEnabled: true,
        paydayDay: null,
        isLastDay: false,
      );
      expect(
        () => service.computeScheduledStartDate(
          year: 2026,
          month: 12,
          config: invalidConfig,
        ),
        throwsArgumentError,
      );
      expect(
        () => service.computeScheduledStartDate(
          year: 2026,
          month: 13,
          config: const PaydayConfig(isLastDay: true),
        ),
        throwsRangeError,
      );
      await expectLater(
        service.ensureCycleExists(
          cycleKey: '2026-13',
          config: const PaydayConfig(isLastDay: true),
          repo: repo,
        ),
        throwsFormatException,
      );
    });
  });

  group('PaydayExpenseService.evaluateRecentCycles', () {
    test(
      'evaluates up to 6 most recent non-future cycles in chronological ascending order and isolates per-cycle adjustments',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-01-01', cents: 1000000),
          _snapshot(accountId: 'cmb', date: '2026-07-09', cents: 1000000),
          _snapshot(accountId: 'cmb', date: '2026-08-05', cents: 1300000),
        ];
        final adjustments = [
          _adjustment(
            id: 'sal-jun',
            cycleKey: '2026-06',
            recordDate: '2026-06-10',
            type: AdjustmentType.salary,
            cents: 500000,
          ),
          _adjustment(
            id: 'sal-jul',
            cycleKey: '2026-07',
            recordDate: '2026-07-10',
            type: AdjustmentType.salary,
            cents: 800000,
          ),
        ];
        final cycles = [
          const PayCycleRow(
            cycleKey: '2026-01',
            startDate: '2026-01-10',
            endDate: '2026-02-09',
            isManualOverride: false,
          ),
          const PayCycleRow(
            cycleKey: '2026-02',
            startDate: '2026-02-10',
            endDate: '2026-03-09',
            isManualOverride: false,
          ),
          const PayCycleRow(
            cycleKey: '2026-03',
            startDate: '2026-03-10',
            endDate: '2026-04-09',
            isManualOverride: false,
          ),
          const PayCycleRow(
            cycleKey: '2026-04',
            startDate: '2026-04-10',
            endDate: '2026-05-09',
            isManualOverride: false,
          ),
          const PayCycleRow(
            cycleKey: '2026-05',
            startDate: '2026-05-10',
            endDate: '2026-06-09',
            isManualOverride: false,
          ),
          const PayCycleRow(
            cycleKey: '2026-06',
            startDate: '2026-06-10',
            endDate: '2026-07-09',
            isManualOverride: false,
          ),
          const PayCycleRow(
            cycleKey: '2026-07',
            startDate: '2026-07-10',
            endDate: '2026-08-09',
            isManualOverride: false,
          ),
          // Future cycle after todayKey must be excluded.
          const PayCycleRow(
            cycleKey: '2026-09',
            startDate: '2026-09-10',
            endDate: '2026-10-09',
            isManualOverride: false,
          ),
        ];

        final reports = service.evaluateRecentCycles(
          cycles: cycles.reversed.toList(),
          todayKey: '2026-08-05',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );

        expect(reports, hasLength(6));
        expect(
          reports.map((r) => r.cycleKey).toList(),
          ['2026-02', '2026-03', '2026-04', '2026-05', '2026-06', '2026-07'],
        );
        // Active cycle 2026-07 has pre-cycle 2026-07-09 and in-cycle 2026-08-05 -> ready!
        // Delta = +300,000, salary = 800,000 -> spending = 500,000.
        expect(reports.last.dataStatus, PayCycleDataStatus.ready);
        expect(reports.last.startRefDate, '2026-07-09');
        expect(reports.last.endRefDate, '2026-08-05');
        expect(reports.last.totalSalaryCents, 800000);
        expect(reports.last.estimatedSpendingCents, 500000);
        // 2026-06 carries forward from 2026-01-01 to 2026-06-09 and ends on 2026-07-09 -> ready,
        // isolating its own 500,000 salary from 2026-07's 800,000 salary.
        expect(reports[4].dataStatus, PayCycleDataStatus.ready);
        expect(reports[4].startRefDate, '2026-06-09');
        expect(reports[4].carriedFromDate, '2026-01-01');
        expect(reports[4].endRefDate, '2026-07-09');
        expect(reports[4].totalSalaryCents, 500000);
        expect(reports[4].estimatedSpendingCents, 500000);
        // 2026-05 has no in-cycle snapshot -> noSnapshot.
        expect(reports[3].dataStatus, PayCycleDataStatus.noSnapshot);
      },
    );

    test(
      'returns empty list for maxCycles <= 0, empty cycles, or all-future cycles',
      () {
        const futureCycles = [
          PayCycleRow(
            cycleKey: '2027-02',
            startDate: '2027-02-10',
            endDate: '2027-03-09',
            isManualOverride: false,
          ),
        ];

        expect(
          service.evaluateRecentCycles(
            cycles: futureCycles,
            todayKey: '2027-02-20',
            accounts: const [],
            snapshots: const [],
            adjustments: const [],
            maxCycles: 0,
          ),
          isEmpty,
        );
        expect(
          service.evaluateRecentCycles(
            cycles: futureCycles,
            todayKey: '2027-02-20',
            accounts: const [],
            snapshots: const [],
            adjustments: const [],
            maxCycles: -3,
          ),
          isEmpty,
        );
        expect(
          service.evaluateRecentCycles(
            cycles: const [],
            todayKey: '2027-02-20',
            accounts: const [],
            snapshots: const [],
            adjustments: const [],
          ),
          isEmpty,
        );
        expect(
          service.evaluateRecentCycles(
            cycles: futureCycles,
            todayKey: '2027-02-09',
            accounts: const [],
            snapshots: const [],
            adjustments: const [],
          ),
          isEmpty,
        );
      },
    );

    test(
      'excludes includeInTotal=false liquid accounts from payday expense calculation',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
          _account(
            id: 'excluded',
            name: '代管资金',
            category: AssetCategory.liquid,
            includeInTotal: false,
          ),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-11-09', cents: 1000000),
          _snapshot(accountId: 'excluded', date: '2026-11-09', cents: 500000),
          _snapshot(accountId: 'cmb', date: '2026-11-20', cents: 1300000),
          _snapshot(accountId: 'excluded', date: '2026-11-20', cents: 9900000),
        ];
        const cycles = [
          PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-11-10',
            endDate: '2026-12-09',
            isManualOverride: false,
          ),
        ];
        final adjustments = [
          _adjustment(
            id: 'sal1',
            cycleKey: '2026-11',
            recordDate: '2026-11-10',
            type: AdjustmentType.salary,
            cents: 1000000,
          ),
        ];

        final reports = service.evaluateRecentCycles(
          cycles: cycles,
          todayKey: '2026-11-20',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );

        expect(reports, hasLength(1));
        // Only cmb counted: 1,000,000 -> 1,300,000 (+300,000), salary 1,000,000 -> 700,000 spending
        expect(reports.single.dataStatus, PayCycleDataStatus.ready);
        expect(reports.single.liquidNetDeltaCents, 300000);
        expect(reports.single.estimatedSpendingCents, 700000);
        expect(reports.single.savingsRate, closeTo(0.3, 1e-12));
      },
    );

    test(
      'suppresses savingsRate (returns null) when confirmed salary exists alongside negative spending warning',
      () {
        final accounts = [
          _account(id: 'cmb', name: '招商银行', category: AssetCategory.liquid),
        ];
        final snapshots = [
          _snapshot(accountId: 'cmb', date: '2026-11-09', cents: 1000000),
          // Liquid grew by +1,300,000, while only 1,000,000 salary was excluded -> -300,000 spending!
          _snapshot(accountId: 'cmb', date: '2026-11-20', cents: 2300000),
        ];
        const cycle = PayCycleRow(
          cycleKey: '2026-11',
          startDate: '2026-11-10',
          endDate: '2026-12-09',
          isManualOverride: false,
        );
        final adjustments = [
          _adjustment(
            id: 'sal1',
            cycleKey: null,
            recordDate: '2026-11-10',
            type: AdjustmentType.salary,
            cents: 1000000,
          ),
        ];

        final report = service.evaluateCycle(
          cycle: cycle,
          todayKey: '2026-11-20',
          accounts: accounts,
          snapshots: snapshots,
          adjustments: adjustments,
        );

        expect(report.dataStatus, PayCycleDataStatus.ready);
        expect(report.hasConfirmedSalary, isTrue);
        expect(report.estimatedSpendingCents, -300000);
        expect(report.hasNegativeSpendingWarning, isTrue);
        expect(report.savingsRate, isNull);
      },
    );

    test(
      'resolveScheduledCycleStartDate resolves current cycle start across pre-payday, post-payday, and Friday-shifted boundaries',
      () {
        const config17 = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 17,
          shiftWeekendToFriday: false,
        );
        expect(
          service.resolveScheduledCycleStartDate(
            todayKey: '2026-12-20',
            config: config17,
          ),
          '2026-12-17',
        );
        expect(
          service.resolveScheduledCycleStartDate(
            todayKey: '2026-12-10',
            config: config17,
          ),
          '2026-11-17',
        );

        // 2026-11-01 is Sunday -> Friday shift moves Nov payday to 2026-10-30.
        const config1Shift = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 1,
          shiftWeekendToFriday: true,
        );
        expect(
          service.resolveScheduledCycleStartDate(
            todayKey: '2026-10-31',
            config: config1Shift,
          ),
          '2026-10-30',
        );
      },
    );
  });
}
