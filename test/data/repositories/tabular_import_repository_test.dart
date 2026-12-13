import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/backup_repository.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/services/tabular_import_service.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late AccountRepository accountRepo;
  late SnapshotRepository snapshotRepo;
  late BackupRepository backupRepo;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    snapshotRepo = SnapshotRepository(db);
    backupRepo = BackupRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('BackupRepository.importAccountSnapshots', () {
    test('respects fillEmptyDatesOnly vs overwriteExistingDates and writes audit logs', () async {
      final cmbId = await accountRepo.createAccount(
        name: '招商银行',
        category: AssetCategory.liquid,
        iconKey: 'cmb',
        accentColor: 0xFFE60012,
        initialBalanceCents: 100000,
        initialDateKey: '2026-12-12',
        now: DateTime(2026, 12, 12, 10),
      );

      // Fill empty dates only: skips 2026-12-12, writes 2026-12-10, creates 微信零钱
      final res1 = await backupRepo.importAccountSnapshots(
        plans: [
          AccountImportPlan(
            existingAccountId: cmbId,
            newAccountName: '招商银行',
            category: AssetCategory.liquid,
            iconKey: 'cmb',
            accentColor: 0xFFE60012,
            snapshots: const [
              ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 80000),
              ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 999999),
            ],
          ),
          const AccountImportPlan(
            existingAccountId: null,
            newAccountName: '微信零钱',
            category: AssetCategory.liquid,
            iconKey: 'wechat',
            accentColor: 0xFF07C160,
            snapshots: [
              ImportedDaySnapshot(dateKey: '2026-12-11', balanceCents: 45000),
            ],
          ),
        ],
        conflictPolicy: ImportConflictPolicy.fillEmptyDatesOnly,
        sourceLabel: '自定义余额表',
        now: DateTime(2026, 12, 13, 12),
      );

      expect(res1.createdAccounts, 1);
      expect(res1.writtenSnapshots, 2);
      expect(res1.skippedConflictSnapshots, 1);

      var snapshots = await snapshotRepo.getAllSnapshots();
      final cmb12 = snapshots.firstWhere(
        (s) => s.accountId == cmbId && s.recordDate == '2026-12-12',
      );
      expect(cmb12.balanceCents, 100000);

      // Overwrite existing dates updates 2026-12-12 and logs delta from 100000 -> 999999
      final res2 = await backupRepo.importAccountSnapshots(
        plans: [
          AccountImportPlan(
            existingAccountId: cmbId,
            newAccountName: '招商银行',
            category: AssetCategory.liquid,
            iconKey: 'cmb',
            accentColor: 0xFFE60012,
            snapshots: const [
              ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 999999),
            ],
          ),
        ],
        conflictPolicy: ImportConflictPolicy.overwriteExistingDates,
        sourceLabel: '银行卡对账单',
        now: DateTime(2026, 12, 13, 13),
      );

      expect(res2.createdAccounts, 0);
      expect(res2.writtenSnapshots, 1);
      expect(res2.skippedConflictSnapshots, 0);

      snapshots = await snapshotRepo.getAllSnapshots();
      final cmb12After = snapshots.firstWhere(
        (s) => s.accountId == cmbId && s.recordDate == '2026-12-12',
      );
      expect(cmb12After.balanceCents, 999999);

      final logs = await db.select(db.balanceEditLogs).get();
      final overwriteLog = logs.firstWhere((l) => l.newCents == 999999);
      expect(overwriteLog.previousCents, 100000);
      expect(overwriteLog.note, '导入 · 银行卡对账单');
    });

    test('uses ImportedDaySnapshot.previousBalanceCents for first snapshot log only', () async {
      final res = await backupRepo.importAccountSnapshots(
        plans: const [
          AccountImportPlan(
            existingAccountId: null,
            newAccountName: '固定收益',
            category: AssetCategory.investment,
            iconKey: 'fixed_income',
            accentColor: 0xFF4F46E5,
            snapshots: [
              ImportedDaySnapshot(
                dateKey: '2026-12-10',
                balanceCents: 0,
                previousBalanceCents: 40000,
              ),
              ImportedDaySnapshot(
                dateKey: '2026-12-12',
                balanceCents: 25000,
                previousBalanceCents: 99999,
              ),
            ],
          ),
        ],
        conflictPolicy: ImportConflictPolicy.fillEmptyDatesOnly,
        sourceLabel: '钱迹账单',
        todayKey: '2026-12-13',
        now: DateTime(2026, 12, 13, 12),
      );

      expect(res.createdAccounts, 1);
      expect(res.writtenSnapshots, 2);

      final logs = await db.select(db.balanceEditLogs).get()
        ..sort((a, b) => a.recordDate.compareTo(b.recordDate));
      expect(logs.length, 2);
      expect(logs[0].recordDate, '2026-12-10');
      expect(logs[0].previousCents, 40000);
      expect(logs[0].newCents, 0);
      expect(logs[1].recordDate, '2026-12-12');
      // Uses latestPriorBalance (0) instead of previousBalanceCents once prior exists
      expect(logs[1].previousCents, 0);
      expect(logs[1].newCents, 25000);
    });
  });
}
