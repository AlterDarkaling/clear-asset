import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase db;
  late PayCycleRepository payCycleRepo;
  late SettingsRepository settingsRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    payCycleRepo = PayCycleRepository(db);
    settingsRepo = SettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('PayCycleRepository', () {
    test(
      'overrideCycleStartDate stitches previous cycle endDate to newStartDate - 1 day',
      () async {
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-11-10',
            endDate: '2026-12-09',
            isManualOverride: false,
          ),
        );
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-12',
            startDate: '2026-12-10',
            endDate: '2027-01-09',
            isManualOverride: false,
          ),
        );

        await payCycleRepo.overrideCycleStartDate(
          cycleKey: '2026-12',
          newStartDate: '2026-12-08',
        );

        final cycles = await payCycleRepo.watchAllCycles().first;
        expect(cycles, hasLength(2));

        final nov = cycles.firstWhere((c) => c.cycleKey == '2026-11');
        final dec = cycles.firstWhere((c) => c.cycleKey == '2026-12');

        expect(nov.startDate, '2026-11-10');
        expect(nov.endDate, '2026-12-07');
        expect(nov.isManualOverride, isFalse);

        expect(dec.startDate, '2026-12-08');
        expect(dec.endDate, '2027-01-09');
        expect(dec.isManualOverride, isTrue);
      },
    );

    test(
      'overrideCycleStartDate does not stretch non-adjacent earlier cycle across a missing month',
      () async {
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-09',
            startDate: '2026-09-10',
            endDate: '2026-10-09',
            isManualOverride: false,
          ),
        );
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-12',
            startDate: '2026-12-10',
            endDate: '2027-01-09',
            isManualOverride: false,
          ),
        );

        await payCycleRepo.overrideCycleStartDate(
          cycleKey: '2026-12',
          newStartDate: '2026-12-08',
        );

        final sep = await payCycleRepo.getCycle('2026-09');
        final dec = await payCycleRepo.getCycle('2026-12');
        expect(sep?.endDate, '2026-10-09');
        expect(dec?.startDate, '2026-12-08');
        expect(dec?.isManualOverride, isTrue);
      },
    );

    test(
      'overrideCycleStartDate rejects dates that invert target or previous cycle',
      () async {
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-11-10',
            endDate: '2026-12-09',
            isManualOverride: false,
          ),
        );
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-12',
            startDate: '2026-12-10',
            endDate: '2027-01-09',
            isManualOverride: false,
          ),
        );

        await expectLater(
          () => payCycleRepo.overrideCycleStartDate(
            cycleKey: '2026-12',
            newStartDate: '2026-11-10',
          ),
          throwsArgumentError,
        );

        await expectLater(
          () => payCycleRepo.overrideCycleStartDate(
            cycleKey: '2026-12',
            newStartDate: '2027-01-10',
          ),
          throwsArgumentError,
        );
      },
    );

    test('persists and watches PaydayConfig cleanly', () async {
      final initial = await payCycleRepo.getConfig();
      expect(
        initial,
        const PaydayConfig(
          paydayEnabled: false,
          paydayDay: null,
          isLastDay: false,
          shiftWeekendToFriday: true,
          defaultSalaryCents: null,
        ),
      );

      const configured = PaydayConfig(
        paydayEnabled: true,
        paydayDay: 10,
        isLastDay: false,
        shiftWeekendToFriday: true,
        defaultSalaryCents: 800000,
      );
      await payCycleRepo.saveConfig(configured);

      expect(await payCycleRepo.getConfig(), configured);
      expect(await payCycleRepo.watchConfig().first, configured);

      const lastDayConfig = PaydayConfig(
        paydayEnabled: true,
        paydayDay: null,
        isLastDay: true,
        shiftWeekendToFriday: false,
        defaultSalaryCents: 950000,
      );
      await payCycleRepo.saveConfig(lastDayConfig);
      expect(await payCycleRepo.getConfig(), lastDayConfig);

      await expectLater(
        () => payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: true,
            paydayDay: 29,
            isLastDay: false,
          ),
        ),
        throwsArgumentError,
      );

      await expectLater(
        () => payCycleRepo.saveConfig(
          const PaydayConfig(
            paydayEnabled: true,
            paydayDay: null,
            isLastDay: false,
          ),
        ),
        throwsArgumentError,
      );
    });

    test(
      'defensively discards out-of-range payday_day, negative salary, and invalid enabled state on decode',
      () async {
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(key: 'payday_enabled', value: 'true'),
            );
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'payday_is_last_day',
                value: 'false',
              ),
            );
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(key: 'payday_day', value: '31'),
            );
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'payday_default_salary_cents',
                value: '-100',
              ),
            );

        final decoded = await payCycleRepo.getConfig();
        expect(decoded.paydayDay, isNull);
        expect(decoded.defaultSalaryCents, isNull);
        expect(decoded.paydayEnabled, isFalse);

        // When payday_is_last_day is true, paydayEnabled stays true even with null paydayDay.
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'payday_is_last_day',
                value: 'true',
              ),
            );
        final lastDayDecoded = await payCycleRepo.getConfig();
        expect(lastDayDecoded.paydayEnabled, isTrue);
        expect(lastDayDecoded.isLastDay, isTrue);
        expect(lastDayDecoded.paydayDay, isNull);
      },
    );

    test('manages dated adjustments with or without cycleKey and validates inputs', () async {
      // Dated adjustments do NOT require a pay cycle row to exist first.
      final standaloneId = await payCycleRepo.addAdjustment(
        recordDate: '2026-12-11',
        type: AdjustmentType.otherInflow,
        amountCents: 50000,
        label: '朋友转账',
      );
      expect(standaloneId, isNotEmpty);

      await expectLater(
        () => payCycleRepo.addAdjustment(
          recordDate: 'invalid-date',
          type: AdjustmentType.salary,
          amountCents: 800000,
        ),
        throwsFormatException,
      );

      await payCycleRepo.upsertCycle(
        const PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-10',
          endDate: '2027-01-09',
          isManualOverride: false,
        ),
      );

      await expectLater(
        () => payCycleRepo.addAdjustment(
          cycleKey: '2026-12',
          recordDate: '2026-12-10',
          type: AdjustmentType.salary,
          amountCents: -1,
        ),
        throwsArgumentError,
      );

      final salaryId = await payCycleRepo.addAdjustment(
        cycleKey: '2026-12',
        recordDate: '2026-12-10',
        type: AdjustmentType.salary,
        amountCents: 800000,
        label: '12月实发工资',
      );
      final investId = await payCycleRepo.addAdjustment(
        cycleKey: '2026-12',
        recordDate: '2026-12-15',
        type: AdjustmentType.toInvestment,
        amountCents: 200000,
        label: '定投沪深300',
      );

      final list = await payCycleRepo.watchAdjustments('2026-12').first;
      expect(list, hasLength(2));
      expect(list.map((e) => e.id), [salaryId, investId]);
      expect(list[0].recordDate, '2026-12-10');
      expect(list[0].type, AdjustmentType.salary.storageValue);
      expect(list[0].amountCents, 800000);
      expect(list[1].recordDate, '2026-12-15');
      expect(list[1].type, AdjustmentType.toInvestment.storageValue);
      expect(list[1].amountCents, 200000);

      await payCycleRepo.deleteAdjustment(salaryId);
      final remaining = await payCycleRepo.getAllAdjustments();
      expect(remaining.map((e) => e.id), [standaloneId, investId]);
    });
  });

  group('SettingsRepository', () {
    test(
      'persists themeMode, gainLossScheme, hideAmountsOnLaunch, biometricLockEnabled',
      () async {
        final defaults = await settingsRepo.getPreferences();
        expect(
          defaults,
          const AppPreferences(
            themeMode: ThemeMode.system,
            gainLossScheme: GainLossColorScheme.greenUpRedDown,
            hideAmountsOnLaunch: false,
            biometricLockEnabled: false,
          ),
        );

        const updated = AppPreferences(
          themeMode: ThemeMode.dark,
          gainLossScheme: GainLossColorScheme.redUpGreenDown,
          hideAmountsOnLaunch: true,
          biometricLockEnabled: true,
        );
        await settingsRepo.updatePreferences(updated);

        expect(await settingsRepo.getPreferences(), updated);
        expect(await settingsRepo.watchPreferences().first, updated);

        const updatedLight = AppPreferences(
          themeMode: ThemeMode.light,
          gainLossScheme: GainLossColorScheme.greenUpRedDown,
          hideAmountsOnLaunch: false,
          biometricLockEnabled: true,
        );
        await settingsRepo.updatePreferences(updatedLight);
        expect(await settingsRepo.watchPreferences().first, updatedLight);
      },
    );
  });
}
