import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/services/payday_expense_service.dart';
import 'package:clear_asset/features/analytics/analytics_providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = PaydayExpenseService();

  group('offsetCycleKey', () {
    test('shifts forward and backward across year boundaries', () {
      expect(offsetCycleKey('2026-01', -1), '2025-12');
      expect(offsetCycleKey('2026-12', 1), '2027-01');
      expect(offsetCycleKey('2026-06', -5), '2026-01');
      expect(offsetCycleKey('2026-06', 6), '2026-12');
    });
  });

  group('computeSafeYBounds', () {
    test('handles empty, single, flat-zero, flat-non-zero, and negative bounds', () {
      expect(computeSafeYBounds([]), (minY: 0.0, maxY: 100.0));
      expect(
        computeSafeYBounds([0.0], includeZero: true),
        (minY: 0.0, maxY: 100.0),
      );
      expect(
        computeSafeYBounds([0.0, 0.0]),
        (minY: -100.0, maxY: 100.0),
      );

      final flatPositive = computeSafeYBounds([500.0, 500.0]);
      expect(flatPositive.minY, lessThan(500.0));
      expect(flatPositive.maxY, greaterThan(500.0));

      final flatSingle = computeSafeYBounds([2000.0]);
      expect(flatSingle.minY, 1800.0);
      expect(flatSingle.maxY, 2200.0);

      final negativeSpan = computeSafeYBounds([-4000.0], includeZero: true);
      expect(negativeSpan.minY, lessThan(-4000.0));
      expect(negativeSpan.maxY, greaterThan(0.0));

      final allNegative = computeSafeYBounds([-500.0, -500.0]);
      expect(allNegative.minY, lessThan(-500.0));
      expect(allNegative.maxY, greaterThan(-500.0));
    });
  });

  group('resolveCurrentCycleKey', () {
    test('resolves active cycle on/after and before monthly payday', () {
      const config = PaydayConfig(
        paydayEnabled: true,
        paydayDay: 15,
        shiftWeekendToFriday: true,
      );

      expect(
        resolveCurrentCycleKey(
          todayKey: '2026-12-12',
          config: config,
          existingCycles: const [],
          service: service,
        ),
        '2026-11',
      );

      expect(
        resolveCurrentCycleKey(
          todayKey: '2026-12-15',
          config: config,
          existingCycles: const [],
          service: service,
        ),
        '2026-12',
      );
    });

    test(
      'handles cross-month Friday shift when paydayDay = 1 shifts into previous calendar month',
      () {
        // 2026-11-01 is Sunday -> shiftWeekendToFriday shifts start to 2026-10-30 (Friday).
        const config = PaydayConfig(
          paydayEnabled: true,
          paydayDay: 1,
          shiftWeekendToFriday: true,
        );

        expect(
          resolveCurrentCycleKey(
            todayKey: '2026-10-30',
            config: config,
            existingCycles: const [],
            service: service,
          ),
          '2026-11',
        );
        expect(
          resolveCurrentCycleKey(
            todayKey: '2026-10-31',
            config: config,
            existingCycles: const [],
            service: service,
          ),
          '2026-11',
        );
        expect(
          resolveCurrentCycleKey(
            todayKey: '2026-10-29',
            config: config,
            existingCycles: const [],
            service: service,
          ),
          '2026-10',
        );
      },
    );

    test('handles isLastDay and prefers persisted manual cycle covering today', () {
      const lastDayConfig = PaydayConfig(
        paydayEnabled: true,
        isLastDay: true,
        shiftWeekendToFriday: true,
      );

      expect(
        resolveCurrentCycleKey(
          todayKey: '2026-12-12',
          config: lastDayConfig,
          existingCycles: const [],
          service: service,
        ),
        '2026-11',
      );
      expect(
        resolveCurrentCycleKey(
          todayKey: '2026-12-31',
          config: lastDayConfig,
          existingCycles: const [],
          service: service,
        ),
        '2026-12',
      );

      const persisted = [
        PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-08',
          endDate: '2027-01-09',
          isManualOverride: true,
        ),
      ];
      expect(
        resolveCurrentCycleKey(
          todayKey: '2026-12-09',
          config: const PaydayConfig(paydayEnabled: true, paydayDay: 10),
          existingCycles: persisted,
          service: service,
        ),
        '2026-12',
      );
    });
  });

  group('ensureRecentPayCycles', () {
    late AppDatabase db;
    late PayCycleRepository repo;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      repo = PayCycleRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('does nothing when paydayEnabled is false', () async {
      await ensureRecentPayCycles(
        todayKey: '2026-12-12',
        config: const PaydayConfig(paydayEnabled: false),
        existingCycles: const [],
        earliestSnapshotDate: '2026-06-01',
        repo: repo,
        service: service,
      );
      expect(await repo.getAllCycles(), isEmpty);
    });

    test('creates up to 6 contiguous cycles back to earliestSnapshotDate', () async {
      const config = PaydayConfig(
        paydayEnabled: true,
        paydayDay: 10,
        shiftWeekendToFriday: true,
      );

      await ensureRecentPayCycles(
        todayKey: '2026-12-12',
        config: config,
        existingCycles: const [],
        earliestSnapshotDate: '2026-01-01',
        repo: repo,
        service: service,
      );

      final cycles = await repo.getAllCycles();
      expect(cycles.map((c) => c.cycleKey).toList(), [
        '2026-07',
        '2026-08',
        '2026-09',
        '2026-10',
        '2026-11',
        '2026-12',
      ]);

      // Verify contiguous non-overlapping dates.
      for (var i = 1; i < cycles.length; i++) {
        final prevEnd = DateTime.parse(cycles[i - 1].endDate);
        final currStart = DateTime.parse(cycles[i].startDate);
        expect(currStart.difference(prevEnd).inDays, 1);
      }
    });

    test('creates only current cycle when earliestSnapshotDate is null', () async {
      const config = PaydayConfig(
        paydayEnabled: true,
        paydayDay: 10,
        shiftWeekendToFriday: true,
      );

      await ensureRecentPayCycles(
        todayKey: '2026-12-12',
        config: config,
        existingCycles: const [],
        earliestSnapshotDate: null,
        repo: repo,
        service: service,
      );

      final cycles = await repo.getAllCycles();
      expect(cycles.map((c) => c.cycleKey).toList(), ['2026-12']);
    });

    test('rethrows StateError when currentCycleKey cannot be materialized', () async {
      const config = PaydayConfig(
        paydayEnabled: true,
        paydayDay: 10,
        shiftWeekendToFriday: true,
      );
      await repo.upsertCycle(
        const PayCycleRow(
          cycleKey: '2026-11',
          startDate: '2026-11-10',
          endDate: '2026-12-10',
          isManualOverride: true,
        ),
      );
      await repo.upsertCycle(
        const PayCycleRow(
          cycleKey: '2027-01',
          startDate: '2026-12-10',
          endDate: '2026-12-10',
          isManualOverride: true,
        ),
      );

      final existingCycles = await repo.getAllCycles();
      await expectLater(
        () => ensureRecentPayCycles(
          todayKey: '2026-12-12',
          config: config,
          existingCycles: existingCycles,
          earliestSnapshotDate: null,
          repo: repo,
          service: service,
        ),
        throwsStateError,
      );
    });
  });
}
