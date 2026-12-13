import 'dart:convert';

import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/backup_repository.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase db;
  late AccountRepository accountRepo;
  late SnapshotRepository snapshotRepo;
  late PayCycleRepository payCycleRepo;
  late SettingsRepository settingsRepo;
  late BackupRepository backupRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    snapshotRepo = SnapshotRepository(db);
    payCycleRepo = PayCycleRepository(db);
    settingsRepo = SettingsRepository(db);
    backupRepo = BackupRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedRichDataset() async {
    final cmbId = await accountRepo.createAccount(
      name: '招商银行',
      category: AssetCategory.liquid,
      iconKey: 'cmb',
      accentColor: 0xFFE60012,
      initialBalanceCents: 4268050,
      initialDateKey: '2026-12-01',
      now: DateTime(2026, 12, 1, 9, 0),
    );
    final fundId = await accountRepo.createAccount(
      name: '沪深300ETF',
      category: AssetCategory.investment,
      iconKey: 'fund',
      accentColor: 0xFF0A84FF,
      initialBalanceCents: 1500000,
      initialDateKey: '2026-12-02',
      now: DateTime(2026, 12, 2, 10, 0),
    );
    final huabeiId = await accountRepo.createAccount(
      name: '花呗',
      category: AssetCategory.liability,
      iconKey: 'huabei',
      accentColor: 0xFF1677FF,
      initialBalanceCents: 300000,
      initialDateKey: '2026-12-02',
      now: DateTime(2026, 12, 2, 11, 0),
    );
    final oldCardId = await accountRepo.createAccount(
      name: '旧储蓄卡',
      category: AssetCategory.liquid,
      iconKey: 'bank',
      accentColor: 0xFF666666,
      initialBalanceCents: 50000,
      initialDateKey: '2026-12-01',
      now: DateTime(2026, 12, 1, 12, 0),
    );

    await snapshotRepo.upsertDailyBalance(
      accountId: cmbId,
      recordDate: '2026-12-03',
      balanceCents: 4500000,
      note: '发薪日核对',
      now: DateTime(2026, 12, 3, 18, 0),
    );
    await snapshotRepo.upsertDailyBalance(
      accountId: fundId,
      recordDate: '2026-12-03',
      balanceCents: 1550025,
      now: DateTime(2026, 12, 3, 18, 5),
    );
    await accountRepo.archiveAccountWithZero(
      oldCardId,
      archiveDateKey: '2026-12-03',
      now: DateTime(2026, 12, 3, 19, 0),
    );
    expect(huabeiId, isNotEmpty);

    await payCycleRepo.upsertCycle(
      const PayCycleRow(
        cycleKey: '2026-12',
        startDate: '2026-12-01',
        endDate: '2026-12-31',
        isManualOverride: true,
      ),
    );
    await payCycleRepo.addAdjustment(
      cycleKey: '2026-12',
      type: AdjustmentType.salary,
      amountCents: 2000000,
      label: '12月工资',
      now: DateTime(2026, 12, 3, 10, 0),
    );
    await payCycleRepo.addAdjustment(
      cycleKey: '2026-12',
      type: AdjustmentType.toInvestment,
      amountCents: 500000,
      now: DateTime(2026, 12, 3, 10, 30),
    );

    await settingsRepo.updatePreferences(
      const AppPreferences(
        themeMode: ThemeMode.dark,
        gainLossScheme: GainLossColorScheme.redUpGreenDown,
        hideAmountsOnLaunch: true,
        biometricLockEnabled: true,
      ),
    );
    await payCycleRepo.saveConfig(
      const PaydayConfig(
        paydayEnabled: true,
        paydayDay: 10,
        isLastDay: false,
        shiftWeekendToFriday: true,
        defaultSalaryCents: 2000000,
      ),
    );
  }

  Future<Map<String, dynamic>> snapshotDbState(AppDatabase targetDb) async {
    return {
      'accounts': await (targetDb.select(targetDb.accounts)
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get(),
      'snapshots': await (targetDb.select(targetDb.balanceSnapshots)
            ..orderBy([
              (t) => OrderingTerm.asc(t.recordDate),
              (t) => OrderingTerm.asc(t.accountId),
            ]))
          .get(),
      'logs': await (targetDb.select(targetDb.balanceEditLogs)
            ..orderBy([
              (t) => OrderingTerm.asc(t.editedAt),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get(),
      'cycles': await (targetDb.select(targetDb.payCycles)
            ..orderBy([
              (t) => OrderingTerm.asc(t.startDate),
              (t) => OrderingTerm.asc(t.cycleKey),
            ]))
          .get(),
      'adjustments': await (targetDb.select(targetDb.cycleAdjustments)
            ..orderBy([
              (t) => OrderingTerm.asc(t.createdAt),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get(),
      'settings': await (targetDb.select(targetDb.appSettings)
            ..orderBy([(t) => OrderingTerm.asc(t.key)]))
          .get(),
    };
  }

  group('BackupRepository JSON backup & restore', () {
    test(
      'round-trip JSON export -> wipe DB -> restore reproduces all 6 tables identically',
      () async {
        await seedRichDataset();
        final originalState = await snapshotDbState(db);
        final exportedAt = DateTime.utc(2026, 12, 12, 8, 30, 0);

        final rawJson = await backupRepo.exportJson(exportedAt: exportedAt);
        final summary = await backupRepo.validateJson(rawJson);

        expect(summary.schemaVersion, BackupRepository.currentSchemaVersion);
        expect(summary.exportedAt, DateKey.formatUtcTimestamp(exportedAt));
        expect(
          summary.accountCount,
          (originalState['accounts'] as List).length,
        );
        expect(
          summary.snapshotCount,
          (originalState['snapshots'] as List).length,
        );
        expect(summary.editLogCount, (originalState['logs'] as List).length);
        expect(
          summary.payCycleCount,
          (originalState['cycles'] as List).length,
        );
        expect(
          summary.adjustmentCount,
          (originalState['adjustments'] as List).length,
        );
        expect(
          summary.settingCount,
          (originalState['settings'] as List).length,
        );

        // Wipe DB completely before restore.
        await db.delete(db.cycleAdjustments).go();
        await db.delete(db.balanceEditLogs).go();
        await db.delete(db.balanceSnapshots).go();
        await db.delete(db.payCycles).go();
        await db.delete(db.accounts).go();
        await db.delete(db.appSettings).go();

        await backupRepo.restoreFromJson(rawJson);

        final restoredState = await snapshotDbState(db);
        expect(restoredState['accounts'], originalState['accounts']);
        expect(restoredState['snapshots'], originalState['snapshots']);
        expect(restoredState['logs'], originalState['logs']);
        expect(restoredState['cycles'], originalState['cycles']);
        expect(restoredState['adjustments'], originalState['adjustments']);
        expect(restoredState['settings'], originalState['settings']);

        final prefs = await settingsRepo.getPreferences();
        expect(prefs.gainLossScheme, GainLossColorScheme.redUpGreenDown);
        expect(prefs.themeMode, ThemeMode.dark);
        expect(prefs.hideAmountsOnLaunch, isTrue);
        expect(prefs.biometricLockEnabled, isTrue);

        final reExportedJson = await backupRepo.exportJson(
          exportedAt: exportedAt,
        );
        expect(reExportedJson, rawJson);
      },
    );

    test(
      'restoreFromJson atomically replaces existing non-empty DB rows without leaving stale data',
      () async {
        await seedRichDataset();
        final exportedAt = DateTime.utc(2026, 12, 12, 8, 30, 0);
        final backupJson = await backupRepo.exportJson(exportedAt: exportedAt);
        final expectedState = await snapshotDbState(db);

        // Mutate DB with completely different records that must disappear on restore.
        final extraId = await accountRepo.createAccount(
          name: '临时账户',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF123456,
          initialBalanceCents: 99900,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 8, 0),
        );
        await payCycleRepo.upsertCycle(
          const PayCycleRow(
            cycleKey: '2026-11',
            startDate: '2026-11-01',
            endDate: '2026-11-30',
            isManualOverride: false,
          ),
        );
        await payCycleRepo.addAdjustment(
          cycleKey: '2026-11',
          type: AdjustmentType.otherInflow,
          amountCents: 10000,
          now: DateTime(2026, 11, 15, 9, 0),
        );
        expect(extraId, isNotEmpty);

        await backupRepo.restoreFromJson(backupJson);

        final restoredState = await snapshotDbState(db);
        expect(restoredState['accounts'], expectedState['accounts']);
        expect(restoredState['snapshots'], expectedState['snapshots']);
        expect(restoredState['logs'], expectedState['logs']);
        expect(restoredState['cycles'], expectedState['cycles']);
        expect(restoredState['adjustments'], expectedState['adjustments']);
        expect(restoredState['settings'], expectedState['settings']);
      },
    );

    test(
      'corrupt JSON, unsupported schemaVersion=99, invalid category, or orphan snapshot accountId throws BackupValidationException and leaves existing DB 100% untouched',
      () async {
        await seedRichDataset();
        final baselineState = await snapshotDbState(db);
        final validJson = await backupRepo.exportJson(
          exportedAt: DateTime.utc(2026, 12, 12, 9, 0, 0),
        );

        Map<String, dynamic> decodeValid() =>
            jsonDecode(validJson) as Map<String, dynamic>;

        final invalidPayloads = <String, String>{
          'corrupt JSON': '{not-valid-json',
          'non-object root': '[]',
          'unsupported schemaVersion=99': jsonEncode(
            decodeValid()..['schemaVersion'] = 99,
          ),
          'non-integer schemaVersion': jsonEncode(
            decodeValid()..['schemaVersion'] = '1',
          ),
          'missing required array': jsonEncode(
            decodeValid()..remove('cycleAdjustments'),
          ),
          'invalid category': jsonEncode(() {
            final map = decodeValid();
            final accounts = (map['accounts'] as List)
                .cast<Map<String, dynamic>>();
            accounts.first['category'] = 'crypto';
            return map;
          }()),
          'invalid adjustment type': jsonEncode(() {
            final map = decodeValid();
            final adjustments = (map['cycleAdjustments'] as List)
                .cast<Map<String, dynamic>>();
            adjustments.first['type'] = 'bonus';
            return map;
          }()),
          'invalid snapshot date': jsonEncode(() {
            final map = decodeValid();
            final snapshots = (map['balanceSnapshots'] as List)
                .cast<Map<String, dynamic>>();
            snapshots.first['recordDate'] = '2026-02-29';
            return map;
          }()),
          'inverted pay cycle dates': jsonEncode(() {
            final map = decodeValid();
            final cycles = (map['payCycles'] as List)
                .cast<Map<String, dynamic>>();
            cycles.first['startDate'] = '2026-12-31';
            cycles.first['endDate'] = '2026-12-01';
            return map;
          }()),
          'negative balanceCents': jsonEncode(() {
            final map = decodeValid();
            final snapshots = (map['balanceSnapshots'] as List)
                .cast<Map<String, dynamic>>();
            snapshots.first['balanceCents'] = -1;
            return map;
          }()),
          'orphan snapshot accountId': jsonEncode(() {
            final map = decodeValid();
            final snapshots = (map['balanceSnapshots'] as List)
                .cast<Map<String, dynamic>>();
            snapshots.first['accountId'] = 'missing-account-id';
            return map;
          }()),
          'orphan edit log accountId': jsonEncode(() {
            final map = decodeValid();
            final logs = (map['balanceEditLogs'] as List)
                .cast<Map<String, dynamic>>();
            logs.first['accountId'] = 'missing-account-id';
            return map;
          }()),
          'orphan cycle adjustment cycleKey': jsonEncode(() {
            final map = decodeValid();
            final adjustments = (map['cycleAdjustments'] as List)
                .cast<Map<String, dynamic>>();
            adjustments.first['cycleKey'] = '1999-01';
            return map;
          }()),
          'duplicate account primary key': jsonEncode(() {
            final map = decodeValid();
            final accounts = (map['accounts'] as List)
                .cast<Map<String, dynamic>>();
            accounts.add(Map<String, dynamic>.from(accounts.first));
            return map;
          }()),
          'duplicate snapshot composite primary key': jsonEncode(() {
            final map = decodeValid();
            final snapshots = (map['balanceSnapshots'] as List)
                .cast<Map<String, dynamic>>();
            snapshots.add(Map<String, dynamic>.from(snapshots.first));
            return map;
          }()),
          'compact rolled-over timestamp': jsonEncode(
            decodeValid()..['exportedAt'] = '20260230T000000Z',
          ),
          'whitespace-padded timestamp': jsonEncode(
            decodeValid()..['exportedAt'] = ' 2026-12-12T00:00:00Z ',
          ),
          'rolled-over calendar date in timestamp': jsonEncode(() {
            final map = decodeValid();
            final snapshots = (map['balanceSnapshots'] as List)
                .cast<Map<String, dynamic>>();
            snapshots.first['updatedAt'] = '2026-02-29T00:00:00Z';
            return map;
          }()),
          'invalid payday_day=31': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.firstWhere((s) => s['key'] == 'payday_day')['value'] = '31';
            return map;
          }()),
          'invalid payday_day=0': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.firstWhere((s) => s['key'] == 'payday_day')['value'] = '0';
            return map;
          }()),
          'negative payday_default_salary_cents': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.firstWhere(
              (s) => s['key'] == 'payday_default_salary_cents',
            )['value'] = '-500';
            return map;
          }()),
          'invalid gain_loss_scheme': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.firstWhere(
              (s) => s['key'] == 'gain_loss_scheme',
            )['value'] = 'purple_up_yellow_down';
            return map;
          }()),
          'invalid theme_mode': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.firstWhere((s) => s['key'] == 'theme_mode')['value'] =
                'amoled';
            return map;
          }()),
          'invalid boolean payday_enabled': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.firstWhere((s) => s['key'] == 'payday_enabled')['value'] =
                'yes';
            return map;
          }()),
          'payday_enabled without payday_day when not last day': jsonEncode(() {
            final map = decodeValid();
            final settings =
                (map['appSettings'] as List).cast<Map<String, dynamic>>();
            settings.removeWhere((s) => s['key'] == 'payday_day');
            return map;
          }()),
        };

        for (final entry in invalidPayloads.entries) {
          await expectLater(
            () => backupRepo.validateJson(entry.value),
            throwsA(isA<BackupValidationException>()),
            reason: 'validateJson should reject ${entry.key}',
          );
          await expectLater(
            () => backupRepo.restoreFromJson(entry.value),
            throwsA(isA<BackupValidationException>()),
            reason: 'restoreFromJson should reject ${entry.key}',
          );

          final currentState = await snapshotDbState(db);
          expect(
            currentState['accounts'],
            baselineState['accounts'],
            reason: 'accounts mutated on ${entry.key}',
          );
          expect(
            currentState['snapshots'],
            baselineState['snapshots'],
            reason: 'snapshots mutated on ${entry.key}',
          );
          expect(
            currentState['logs'],
            baselineState['logs'],
            reason: 'logs mutated on ${entry.key}',
          );
          expect(
            currentState['cycles'],
            baselineState['cycles'],
            reason: 'cycles mutated on ${entry.key}',
          );
          expect(
            currentState['adjustments'],
            baselineState['adjustments'],
            reason: 'adjustments mutated on ${entry.key}',
          );
          expect(
            currentState['settings'],
            baselineState['settings'],
            reason: 'settings mutated on ${entry.key}',
          );
        }
      },
    );
  });

  group('BackupRepository daily CSV export', () {
    test(
      'exportDailyCsv produces UTF-8 BOM header and exact carry-forward daily yuan rows',
      () async {
        final cashId = await accountRepo.createAccount(
          name: '招商, "VIP"卡',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 100050,
          initialDateKey: '2026-12-01',
          now: DateTime(2026, 12, 1, 9, 0),
        );
        final investId = await accountRepo.createAccount(
          name: '沪深300',
          category: AssetCategory.investment,
          iconKey: 'fund',
          accentColor: 0xFF0A84FF,
          initialBalanceCents: 200000,
          initialDateKey: '2026-12-02',
          now: DateTime(2026, 12, 2, 9, 0),
        );
        final debtId = await accountRepo.createAccount(
          name: '=SUM(A1)',
          category: AssetCategory.liability,
          iconKey: 'huabei',
          accentColor: 0xFF1677FF,
          initialBalanceCents: 150000,
          initialDateKey: '2026-12-01',
          now: DateTime(2026, 12, 1, 10, 0),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cashId,
          recordDate: '2026-12-03',
          balanceCents: 250075,
          now: DateTime(2026, 12, 3, 12, 0),
        );
        expect(investId, isNotEmpty);
        expect(debtId, isNotEmpty);

        final csv = await backupRepo.exportDailyCsv(todayKey: '2026-12-04');
        expect(csv.startsWith('\uFEFF'), isTrue);

        final lines = const LineSplitter().convert(csv.substring(1));
        expect(
          lines,
          [
            '日期,总资产,流动资金,投资理财,总负债,净资产,"招商, ""VIP""卡",沪深300,\'=SUM(A1)',
            '2026-12-01,1000.50,1000.50,0.00,1500.00,-499.50,1000.50,0.00,1500.00',
            '2026-12-02,3000.50,1000.50,2000.00,1500.00,1500.50,1000.50,2000.00,1500.00',
            '2026-12-03,4500.75,2500.75,2000.00,1500.00,3000.75,2500.75,2000.00,1500.00',
            '2026-12-04,4500.75,2500.75,2000.00,1500.00,3000.75,2500.75,2000.00,1500.00',
          ],
        );
      },
    );

    test(
      'exportDailyCsv outputs BOM + header only when no snapshots exist on or before todayKey',
      () async {
        await accountRepo.createAccount(
          name: '现金',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF00AA00,
        );

        final csv = await backupRepo.exportDailyCsv(todayKey: '2026-12-12');
        expect(csv, '\uFEFF日期,总资产,流动资金,投资理财,总负债,净资产,现金');
      },
    );
  });
}
