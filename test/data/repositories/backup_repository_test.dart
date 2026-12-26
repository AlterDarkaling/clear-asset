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
import 'package:clear_asset/domain/services/tabular_import_service.dart';
import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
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
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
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
      recordDate: '2026-12-03',
      type: AdjustmentType.salary,
      amountCents: 2000000,
      label: '12月工资',
      now: DateTime(2026, 12, 3, 10, 0),
    );
    await payCycleRepo.addAdjustment(
      recordDate: '2026-12-04',
      type: AdjustmentType.toInvestment,
      amountCents: 500000,
      now: DateTime(2026, 12, 4, 10, 30),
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

        // Default restore resets biometric_lock_enabled to false (prevents device lockout).
        await backupRepo.restoreFromJson(rawJson);
        expect((await settingsRepo.getPreferences()).biometricLockEnabled, isFalse);

        // Lossless round-trip with resetBiometricLock: false preserves all 6 tables identically.
        await backupRepo.restoreFromJson(rawJson, resetBiometricLock: false);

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
          recordDate: '2026-11-15',
          type: AdjustmentType.otherInflow,
          amountCents: 10000,
          now: DateTime(2026, 11, 15, 9, 0),
        );
        expect(extraId, isNotEmpty);

        await backupRepo.restoreFromJson(backupJson, resetBiometricLock: false);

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

  group('BackupRepository v1.2.0 includeInTotal, migration & import continuity', () {
    test(
      'exportJson/restoreFromJson round-trips includeInTotal and defaults missing v1 field to true',
      () async {
        await accountRepo.createAccount(
          name: '计入卡',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          includeInTotal: true,
        );
        await accountRepo.createAccount(
          name: '不计入卡',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF007AFF,
          includeInTotal: false,
        );

        final exported = await backupRepo.exportJson();
        final decoded = jsonDecode(exported) as Map<String, dynamic>;
        final accountsList = (decoded['accounts'] as List).cast<Map<String, dynamic>>();
        expect(accountsList.first['includeInTotal'], isTrue);
        expect(accountsList.last['includeInTotal'], isFalse);

        // Round-trip preserves includeInTotal=false
        await backupRepo.restoreFromJson(exported);
        final restored = await accountRepo.getAllAccounts();
        expect(restored.firstWhere((a) => a.name == '不计入卡').includeInTotal, isFalse);

        // Legacy v1 JSON lacking includeInTotal defaults to true
        for (final a in accountsList) {
          a.remove('includeInTotal');
        }
        await backupRepo.restoreFromJson(jsonEncode(decoded));
        final migrated = await accountRepo.getAllAccounts();
        expect(migrated.every((a) => a.includeInTotal), isTrue);
      },
    );

    test(
      'SQLite v1 database without include_in_total upgrades cleanly to v2 with default true',
      () async {
        final v1Db = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
                CREATE TABLE accounts (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  category TEXT NOT NULL,
                  icon_key TEXT NOT NULL,
                  accent_color INTEGER NOT NULL,
                  sort_order INTEGER NOT NULL,
                  is_archived INTEGER NOT NULL DEFAULT 0,
                  archived_at TEXT,
                  created_at TEXT NOT NULL
                )
              ''');
              rawDb.execute('''
                INSERT INTO accounts (
                  id, name, category, icon_key, accent_color, sort_order, is_archived, created_at
                ) VALUES (
                  'legacy_acc', '历史招商卡', 'liquid', 'cmb', 1, 0, 0, '2026-01-01T00:00:00Z'
                )
              ''');
              rawDb.execute('''
                CREATE TABLE balance_edit_logs (
                  id TEXT NOT NULL PRIMARY KEY,
                  account_id TEXT NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
                  record_date TEXT NOT NULL,
                  previous_cents INTEGER NOT NULL,
                  new_cents INTEGER NOT NULL,
                  edited_at TEXT NOT NULL,
                  note TEXT
                )
              ''');
              rawDb.execute('''
                CREATE TABLE pay_cycles (
                  cycle_key TEXT NOT NULL PRIMARY KEY,
                  start_date TEXT NOT NULL,
                  end_date TEXT NOT NULL,
                  is_manual_override INTEGER NOT NULL DEFAULT 0
                )
              ''');
              rawDb.execute('''
                INSERT INTO pay_cycles (cycle_key, start_date, end_date, is_manual_override)
                VALUES ('2026-11', '2026-11-17', '2026-12-16', 0)
              ''');
              rawDb.execute('''
                CREATE TABLE cycle_adjustments (
                  id TEXT NOT NULL PRIMARY KEY,
                  cycle_key TEXT NOT NULL,
                  type TEXT NOT NULL,
                  amount_cents INTEGER NOT NULL,
                  label TEXT,
                  created_at TEXT NOT NULL
                )
              ''');
              rawDb.execute('''
                INSERT INTO cycle_adjustments (
                  id, cycle_key, type, amount_cents, label, created_at
                ) VALUES (
                  'legacy_adj', '2026-11', 'salary', 1000000, '旧版工资', '2026-11-20T09:00:00Z'
                )
              ''');
              rawDb.execute('PRAGMA user_version = 1');
            },
          ),
        );
        try {
          final rows = await AccountRepository(v1Db).getAllAccounts();
          expect(rows, hasLength(1));
          expect(rows.single.name, '历史招商卡');
          expect(rows.single.includeInTotal, isTrue);

          final adjs = await PayCycleRepository(v1Db).getAllAdjustments();
          expect(adjs, hasLength(1));
          expect(adjs.single.recordDate, '2026-11-17');
          expect(adjs.single.amountCents, 1000000);
        } finally {
          await v1Db.close();
        }
      },
    );

    test(
      'AppDatabase upgrades v3 -> v4 rebuilding cycle_adjustments, handling orphan & malformed created_at fallbacks, and creating date index',
      () async {
        final v3Db = AppDatabase(
          NativeDatabase.memory(
            setup: (rawDb) {
              rawDb.execute('''
                CREATE TABLE accounts (
                  id TEXT NOT NULL PRIMARY KEY,
                  name TEXT NOT NULL,
                  category TEXT NOT NULL,
                  icon_key TEXT NOT NULL,
                  accent_color INTEGER NOT NULL,
                  sort_order INTEGER NOT NULL DEFAULT 0,
                  include_in_total INTEGER NOT NULL DEFAULT 1,
                  is_archived INTEGER NOT NULL DEFAULT 0,
                  archived_at TEXT,
                  created_at TEXT NOT NULL
                )
              ''');
              rawDb.execute('''
                CREATE TABLE balance_snapshots (
                  account_id TEXT NOT NULL,
                  record_date TEXT NOT NULL,
                  balance_cents INTEGER NOT NULL,
                  updated_at TEXT NOT NULL,
                  PRIMARY KEY (account_id, record_date)
                )
              ''');
              rawDb.execute('''
                CREATE TABLE balance_edit_logs (
                  id TEXT NOT NULL PRIMARY KEY,
                  account_id TEXT NOT NULL,
                  record_date TEXT NOT NULL,
                  previous_cents INTEGER NOT NULL,
                  new_cents INTEGER NOT NULL,
                  edited_at TEXT NOT NULL,
                  note TEXT
                )
              ''');
              rawDb.execute('''
                CREATE TABLE pay_cycles (
                  cycle_key TEXT NOT NULL PRIMARY KEY,
                  start_date TEXT NOT NULL,
                  end_date TEXT NOT NULL,
                  is_manual_override INTEGER NOT NULL DEFAULT 0
                )
              ''');
              rawDb.execute('''
                INSERT INTO pay_cycles (cycle_key, start_date, end_date, is_manual_override)
                VALUES ('2026-11', '2026-11-17', '2026-12-16', 0)
              ''');
              rawDb.execute('''
                CREATE TABLE cycle_adjustments (
                  id TEXT NOT NULL PRIMARY KEY,
                  cycle_key TEXT NOT NULL REFERENCES pay_cycles (cycle_key) ON DELETE CASCADE,
                  type TEXT NOT NULL,
                  amount_cents INTEGER NOT NULL,
                  label TEXT,
                  created_at TEXT NOT NULL
                )
              ''');
              rawDb.execute(
                'CREATE INDEX idx_cycle_adjustments_cycle_created ON cycle_adjustments (cycle_key, created_at)',
              );
              rawDb.execute('''
                INSERT INTO cycle_adjustments (
                  id, cycle_key, type, amount_cents, label, created_at
                ) VALUES
                  ('adj_linked', '2026-11', 'salary', 1000000, '工资', '2026-11-20T09:00:00Z'),
                  ('adj_orphan', '2026-09', 'other_inflow', 50000, '孤儿周期', '2026-09-18T10:00:00Z'),
                  ('adj_bad_ts', '2026-08', 'other_inflow', 10000, '坏时间', 'bad')
              ''');
              rawDb.execute('''
                CREATE TABLE app_settings (
                  key TEXT NOT NULL PRIMARY KEY,
                  value TEXT NOT NULL
                )
              ''');
              rawDb.execute('PRAGMA user_version = 3');
            },
          ),
        );
        try {
          final repo = PayCycleRepository(v3Db);
          final adjs = await repo.getAllAdjustments();
          final byId = {for (final a in adjs) a.id: a};
          expect(byId['adj_linked']!.recordDate, '2026-11-17');
          expect(byId['adj_orphan']!.recordDate, '2026-09-18');
          expect(byId['adj_bad_ts']!.recordDate, '2000-01-01');

          // Standalone null cycleKey insert succeeds after v4 table rebuild.
          final newId = await repo.addAdjustment(
            cycleKey: null,
            recordDate: '2026-12-17',
            type: AdjustmentType.salary,
            amountCents: 1200000,
          );
          expect(newId, isNotEmpty);

          // New index exists.
          final indexes = await v3Db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'cycle_adjustments'",
              )
              .get();
          expect(
            indexes.map((r) => r.read<String>('name')),
            contains('idx_cycle_adjustments_date_created'),
          );
        } finally {
          await v3Db.close();
        }
      },
    );

    test(
      'backup restore handles legacy adjustments missing recordDate, standalone null cycleKey, and rejects missing/malformed/future recordDate',
      () async {
        final basePayload = <String, dynamic>{
          'schemaVersion': BackupRepository.currentSchemaVersion,
          'exportedAt': '2026-12-12T10:00:00.000000Z',
          'accounts': const <Map<String, dynamic>>[],
          'balanceSnapshots': const <Map<String, dynamic>>[],
          'balanceEditLogs': const <Map<String, dynamic>>[],
          'payCycles': [
            {
              'cycleKey': '2026-11',
              'startDate': '2026-11-17',
              'endDate': '2026-12-16',
              'isManualOverride': false,
            },
          ],
          'cycleAdjustments': [
            // Legacy v1-v3 item without recordDate -> backfills 2026-11-17
            {
              'id': 'legacy-1',
              'cycleKey': '2026-11',
              'type': 'salary',
              'amountCents': 1000000,
              'label': '旧版工资',
              'createdAt': '2026-11-18T08:00:00.000000Z',
            },
            // Standalone v4 item with cycleKey: null + recordDate
            {
              'id': 'v4-standalone',
              'cycleKey': null,
              'recordDate': '2026-12-10',
              'type': 'other_inflow',
              'amountCents': 50000,
              'label': '报销',
              'createdAt': '2026-12-10T08:00:00.000000Z',
            },
          ],
          'appSettings': const <Map<String, dynamic>>[],
        };

        await backupRepo.restoreFromJson(
          jsonEncode(basePayload),
          todayKey: '2026-12-12',
        );
        final restored = await PayCycleRepository(db).getAllAdjustments();
        expect(restored, hasLength(2));
        expect(restored[0].id, 'legacy-1');
        expect(restored[0].recordDate, '2026-11-17');
        expect(restored[1].id, 'v4-standalone');
        expect(restored[1].cycleKey, isNull);
        expect(restored[1].recordDate, '2026-12-10');

        // Missing both cycleKey and recordDate -> rejected.
        final missingBoth = Map<String, dynamic>.from(basePayload)
          ..['cycleAdjustments'] = [
            {
              'id': 'bad-missing',
              'cycleKey': null,
              'type': 'salary',
              'amountCents': 1000,
              'createdAt': '2026-12-10T08:00:00.000000Z',
            },
          ];
        await expectLater(
          backupRepo.restoreFromJson(
            jsonEncode(missingBoth),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );

        // Malformed recordDate -> rejected.
        final malformedDate = Map<String, dynamic>.from(basePayload)
          ..['cycleAdjustments'] = [
            {
              'id': 'bad-date',
              'cycleKey': null,
              'recordDate': '2026-13-40',
              'type': 'salary',
              'amountCents': 1000,
              'createdAt': '2026-12-10T08:00:00.000000Z',
            },
          ];
        await expectLater(
          backupRepo.restoreFromJson(
            jsonEncode(malformedDate),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );

        // Future recordDate > todayKey -> rejected.
        final futureDate = Map<String, dynamic>.from(basePayload)
          ..['cycleAdjustments'] = [
            {
              'id': 'future-date',
              'cycleKey': null,
              'recordDate': '2026-12-30',
              'type': 'salary',
              'amountCents': 1000,
              'createdAt': '2026-12-10T08:00:00.000000Z',
            },
          ];
        await expectLater(
          backupRepo.restoreFromJson(
            jsonEncode(futureDate),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );
      },
    );

    test(
      'importAccountSnapshots writes chronological previousCents and clean note without parentheses',
      () async {
        final accId = await accountRepo.createAccount(
          name: '微信零钱通',
          category: AssetCategory.liquid,
          iconKey: 'wechat_lingqiantong',
          accentColor: 0xFFD97706,
          initialBalanceCents: 100000,
          initialDateKey: '2026-12-01',
          now: DateTime(2026, 12, 1, 9, 0),
        );

        await backupRepo.importAccountSnapshots(
          plans: [
            AccountImportPlan(
              existingAccountId: accId,
              newAccountName: '微信零钱通',
              category: AssetCategory.liquid,
              iconKey: 'wechat_lingqiantong',
              accentColor: 0xFFD97706,
              snapshots: const [
                ImportedDaySnapshot(dateKey: '2026-12-05', balanceCents: 150000),
                ImportedDaySnapshot(dateKey: '2026-12-08', balanceCents: 120000),
              ],
            ),
          ],
          conflictPolicy: ImportConflictPolicy.overwriteExistingDates,
          sourceLabel: '钱迹账单',
          now: DateTime(2026, 12, 10, 12, 0),
        );

        final logs = await (db.select(db.balanceEditLogs)
              ..where((l) => l.accountId.equals(accId))
              ..orderBy([(l) => OrderingTerm.asc(l.recordDate)]))
            .get();
        expect(logs, hasLength(3));
        expect(logs[1].previousCents, 100000);
        expect(logs[1].newCents, 150000);
        expect(logs[1].note, '导入 · 钱迹账单');
        expect(logs[2].previousCents, 150000);
        expect(logs[2].newCents, 120000);
        expect(logs[2].note, '导入 · 钱迹账单');
      },
    );

    test(
      'getCurrentDataStats and clearLocalData support snapshotsAndLogsOnly vs allLocalData safely',
      () async {
        await seedRichDataset();

        final stats = await backupRepo.getCurrentDataStats();
        expect(stats.accountCount, 4);
        expect(stats.snapshotCount, 7);
        expect(stats.editLogCount, greaterThanOrEqualTo(7));
        expect(stats.adjustmentCount, greaterThanOrEqualTo(2));
        expect(stats.hasAnyData, isTrue);

        // 1. Clear snapshots/logs only -> accounts & settings survive
        await backupRepo.clearLocalData(ClearDataScope.snapshotsAndLogsOnly);
        final afterRecordsClear = await backupRepo.getCurrentDataStats();
        expect(afterRecordsClear.accountCount, 4);
        expect(afterRecordsClear.snapshotCount, 0);
        expect(afterRecordsClear.editLogCount, 0);
        expect(afterRecordsClear.adjustmentCount, 0);
        expect((await payCycleRepo.watchConfig().first).paydayDay, 10);
        expect(await db.select(db.appSettings).get(), isNotEmpty);

        // 2. Full reset -> all 6 tables wiped cleanly
        await backupRepo.clearLocalData(ClearDataScope.allLocalData);
        final afterFullClear = await backupRepo.getCurrentDataStats();
        expect(afterFullClear.hasAnyData, isFalse);
        expect(await db.select(db.payCycles).get(), isEmpty);
        expect(await db.select(db.appSettings).get(), isEmpty);
      },
    );

    test(
      'exportDailyCsv labels excluded account headers with [未计入] and importAccountSnapshots skips dates after todayKey',
      () async {
        await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 100000,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 9),
        );
        await accountRepo.createAccount(
          name: '外借款',
          category: AssetCategory.liquid,
          iconKey: 'cash',
          accentColor: 0xFF007AFF,
          includeInTotal: false,
          initialBalanceCents: 200000,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 10),
        );

        final csv = await backupRepo.exportDailyCsv(todayKey: '2026-12-10');
        final headerLine = const LineSplitter().convert(csv.substring(1)).first;
        expect(
          headerLine,
          '日期,总资产,流动资金,投资理财,总负债,净资产,招商银行,外借款 [未计入]',
        );

        final result = await backupRepo.importAccountSnapshots(
          plans: const [
            AccountImportPlan(
              existingAccountId: null,
              newAccountName: '新导入卡',
              category: AssetCategory.liquid,
              iconKey: 'bank',
              accentColor: 0xFF007AFF,
              snapshots: [
                ImportedDaySnapshot(dateKey: '2026-12-09', balanceCents: 50000),
                ImportedDaySnapshot(dateKey: '2099-01-01', balanceCents: 999999),
              ],
            ),
          ],
          conflictPolicy: ImportConflictPolicy.overwriteExistingDates,
          sourceLabel: '余额表',
          todayKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 12),
        );
        expect(result.writtenSnapshots, 1);
        final allSnaps = await snapshotRepo.getAllSnapshots();
        expect(allSnaps.any((s) => s.recordDate == '2099-01-01'), isFalse);
      },
    );

    test(
      'validateJson rejects extreme dates, future snapshots, malformed cycleKey, unknown settings keys, and oversized cents',
      () async {
        await seedRichDataset();
        final baseJson = await backupRepo.exportJson(
          exportedAt: DateTime.utc(2026, 12, 12, 9, 0),
        );
        Map<String, dynamic> decode() =>
            jsonDecode(baseJson) as Map<String, dynamic>;

        // Extreme historical date (0000-01-01 DoS)
        final extremeDate = decode();
        (extremeDate['balanceSnapshots'] as List<dynamic>).first['recordDate'] =
            '0000-01-01';
        await expectLater(
          () => backupRepo.validateJson(
            jsonEncode(extremeDate),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );

        // Future snapshot date
        final futureDate = decode();
        (futureDate['balanceSnapshots'] as List<dynamic>).first['recordDate'] =
            '2026-12-13';
        await expectLater(
          () => backupRepo.validateJson(
            jsonEncode(futureDate),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );

        // Malformed cycleKey
        final badCycle = decode();
        badCycle['payCycles'] = [
          {
            'cycleKey': 'bad',
            'startDate': '2026-12-01',
            'endDate': '2026-12-10',
            'isManualOverride': false,
          },
        ];
        badCycle['cycleAdjustments'] = <dynamic>[];
        await expectLater(
          () => backupRepo.validateJson(
            jsonEncode(badCycle),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );

        // Unknown appSettings key
        final unknownSetting = decode();
        (unknownSetting['appSettings'] as List<dynamic>).add({
          'key': 'arbitrary_injected_key',
          'value': 'evil',
        });
        await expectLater(
          () => backupRepo.validateJson(
            jsonEncode(unknownSetting),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );

        // Oversized balanceCents beyond safe bounds
        final hugeCents = decode();
        (hugeCents['balanceSnapshots'] as List<dynamic>).first['balanceCents'] =
            BackupRepository.maxCents + 1;
        await expectLater(
          () => backupRepo.validateJson(
            jsonEncode(hugeCents),
            todayKey: '2026-12-12',
          ),
          throwsA(isA<BackupValidationException>()),
        );
      },
    );

    test(
      'importAccountSnapshots skips ghost accounts with only future/negative snapshots and refuses archived targets',
      () async {
        final archivedId = await accountRepo.createAccount(
          name: '已归档卡',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 10000,
          initialDateKey: '2026-12-01',
          now: DateTime(2026, 12, 1, 9),
        );
        await accountRepo.archiveAccountWithZero(
          archivedId,
          archiveDateKey: '2026-12-05',
          now: DateTime(2026, 12, 5, 9),
        );

        final ghostRes = await backupRepo.importAccountSnapshots(
          plans: const [
            AccountImportPlan(
              existingAccountId: null,
              newAccountName: '幽灵账户',
              category: AssetCategory.liquid,
              iconKey: 'bank',
              accentColor: 0xFF0057CC,
              snapshots: [
                ImportedDaySnapshot(dateKey: '2099-01-01', balanceCents: 5000),
                ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: -100),
              ],
            ),
          ],
          conflictPolicy: ImportConflictPolicy.overwriteExistingDates,
          sourceLabel: '测试',
          todayKey: '2026-12-12',
          now: DateTime(2026, 12, 12, 9),
        );
        expect(ghostRes.createdAccounts, 0);
        expect(ghostRes.writtenSnapshots, 0);
        expect(
          (await accountRepo.getAllAccounts()).any((a) => a.name == '幽灵账户'),
          isFalse,
        );

        await expectLater(
          () => backupRepo.importAccountSnapshots(
            plans: [
              AccountImportPlan(
                existingAccountId: archivedId,
                newAccountName: '已归档卡',
                category: AssetCategory.liquid,
                iconKey: 'cmb',
                accentColor: 0xFFE60012,
                snapshots: const [
                  ImportedDaySnapshot(
                    dateKey: '2026-12-10',
                    balanceCents: 88800,
                  ),
                ],
              ),
            ],
            conflictPolicy: ImportConflictPolicy.overwriteExistingDates,
            sourceLabel: '测试',
            todayKey: '2026-12-12',
            now: DateTime(2026, 12, 12, 9),
          ),
          throwsStateError,
        );
      },
    );
  });
}
