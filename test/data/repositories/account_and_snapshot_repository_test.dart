import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late AccountRepository accountRepo;
  late SnapshotRepository snapshotRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    snapshotRepo = SnapshotRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('AccountRepository & SnapshotRepository', () {
    test(
      'same-day multiple edits collapse to single snapshot while preserving two edit log rows',
      () async {
        final cmbId = await accountRepo.createAccount(
          name: '招商银行',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
        );

        await snapshotRepo.upsertDailyBalance(
          accountId: cmbId,
          recordDate: '2026-12-12',
          balanceCents: 50000,
          now: DateTime(2026, 12, 12, 9, 0),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: cmbId,
          recordDate: '2026-12-12',
          balanceCents: 62000,
          note: '晚间复核',
          now: DateTime(2026, 12, 12, 18, 30),
        );

        final snapshots = await snapshotRepo.getAllSnapshots();
        expect(snapshots, hasLength(1));
        expect(snapshots.single.accountId, cmbId);
        expect(snapshots.single.recordDate, '2026-12-12');
        expect(snapshots.single.balanceCents, 62000);
        expect(await snapshotRepo.watchAllSnapshots().first, snapshots);

        final logs = await snapshotRepo.watchEditLogs(cmbId).first;
        expect(logs, hasLength(2));
        expect(logs[0].previousCents, 50000);
        expect(logs[0].newCents, 62000);
        expect(logs[0].note, '晚间复核');
        expect(logs[1].previousCents, 0);
        expect(logs[1].newCents, 50000);
        expect(logs[1].note, isNull);
      },
    );

    test('backfilling past date does not overwrite later snapshot', () async {
      final accountId = await accountRepo.createAccount(
        name: '支付宝',
        category: AssetCategory.liquid,
        iconKey: 'alipay',
        accentColor: 0xFF1677FF,
      );

      await snapshotRepo.upsertDailyBalance(
        accountId: accountId,
        recordDate: '2026-12-10',
        balanceCents: 10000,
        now: DateTime(2026, 12, 12, 10, 0),
      );
      await snapshotRepo.upsertDailyBalance(
        accountId: accountId,
        recordDate: '2026-12-05',
        balanceCents: 5000,
        now: DateTime(2026, 12, 12, 10, 5),
      );

      final snapshots = await snapshotRepo.getAllSnapshots();
      expect(snapshots, hasLength(2));
      expect(snapshots[0].recordDate, '2026-12-05');
      expect(snapshots[0].balanceCents, 5000);
      expect(snapshots[1].recordDate, '2026-12-10');
      expect(snapshots[1].balanceCents, 10000);

      final logs = await snapshotRepo.watchEditLogs(accountId).first;
      expect(logs, hasLength(2));
      expect(logs[0].recordDate, '2026-12-05');
      expect(logs[0].previousCents, 0);
      expect(logs[0].newCents, 5000);
    });

    test('rejects future recordDate with ArgumentError', () async {
      final accountId = await accountRepo.createAccount(
        name: '微信零钱',
        category: AssetCategory.liquid,
        iconKey: 'wechat',
        accentColor: 0xFF07C160,
      );

      await expectLater(
        () => snapshotRepo.upsertDailyBalance(
          accountId: accountId,
          recordDate: '2026-12-13',
          balanceCents: 10000,
          now: DateTime(2026, 12, 12, 23, 59),
        ),
        throwsArgumentError,
      );

      expect(await snapshotRepo.getAllSnapshots(), isEmpty);
      expect(await snapshotRepo.watchEditLogs(accountId).first, isEmpty);
    });

    test('rejects negative balanceCents with ArgumentError', () async {
      final accountId = await accountRepo.createAccount(
        name: '花呗',
        category: AssetCategory.liability,
        iconKey: 'huabei',
        accentColor: 0xFF1677FF,
      );

      await expectLater(
        () => snapshotRepo.upsertDailyBalance(
          accountId: accountId,
          recordDate: '2026-12-12',
          balanceCents: -100,
          now: DateTime(2026, 12, 12, 12, 0),
        ),
        throwsArgumentError,
      );

      expect(await snapshotRepo.getAllSnapshots(), isEmpty);
    });

    test(
      'fixed-width UTC timestamps order .123000Z before .123200Z in SQLite queries',
      () async {
        final accountId = await accountRepo.createAccount(
          name: '时间戳测试',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          now: DateTime.utc(2026, 12, 12, 10, 0, 0),
        );

        await snapshotRepo.upsertDailyBalance(
          accountId: accountId,
          recordDate: '2026-12-12',
          balanceCents: 10000,
          now: DateTime.utc(2026, 12, 12, 10, 0, 0, 123, 0),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: accountId,
          recordDate: '2026-12-12',
          balanceCents: 20000,
          now: DateTime.utc(2026, 12, 12, 10, 0, 0, 123, 200),
        );

        final logs = await snapshotRepo.watchEditLogs(accountId).first;
        expect(logs, hasLength(2));
        expect(logs[0].editedAt, '2026-12-12T10:00:00.123200Z');
        expect(logs[0].newCents, 20000);
        expect(logs[1].editedAt, '2026-12-12T10:00:00.123000Z');
        expect(logs[1].newCents, 10000);
      },
    );

    test(
      'archiveAccountWithZero writes zero snapshot on archiveDate and hides from active stream; restoreAccount unhides while keeping historical zero',
      () async {
        final fixedNow = DateTime(2026, 12, 12, 12, 0);
        final accountId = await accountRepo.createAccount(
          name: '定期存款',
          category: AssetCategory.investment,
          iconKey: 'bank',
          accentColor: 0xFF3B82F6,
          initialBalanceCents: 150000,
          initialDateKey: '2026-12-01',
          now: fixedNow,
        );

        expect(
          (await accountRepo.watchActiveAccounts().first).map((a) => a.id),
          [accountId],
        );
        expect(await accountRepo.watchArchivedAccounts().first, isEmpty);

        await accountRepo.archiveAccountWithZero(
          accountId,
          archiveDateKey: '2026-12-12',
          now: fixedNow,
        );

        expect(await accountRepo.watchActiveAccounts().first, isEmpty);
        final archived = await accountRepo.watchArchivedAccounts().first;
        expect(archived, hasLength(1));
        expect(archived.single.id, accountId);
        expect(archived.single.isArchived, isTrue);
        expect(archived.single.archivedAt, '2026-12-12');

        final snapshotsAfterArchive = await snapshotRepo.getAllSnapshots();
        expect(snapshotsAfterArchive, hasLength(2));
        expect(snapshotsAfterArchive[0].recordDate, '2026-12-01');
        expect(snapshotsAfterArchive[0].balanceCents, 150000);
        expect(snapshotsAfterArchive[1].recordDate, '2026-12-12');
        expect(snapshotsAfterArchive[1].balanceCents, 0);

        final logs = await snapshotRepo.watchEditLogs(accountId).first;
        expect(logs.first.recordDate, '2026-12-12');
        expect(logs.first.previousCents, 150000);
        expect(logs.first.newCents, 0);

        await accountRepo.restoreAccount(accountId);

        final restoredActive = await accountRepo.watchActiveAccounts().first;
        expect(restoredActive, hasLength(1));
        expect(restoredActive.single.id, accountId);
        expect(restoredActive.single.isArchived, isFalse);
        expect(restoredActive.single.archivedAt, isNull);
        expect(await accountRepo.watchArchivedAccounts().first, isEmpty);

        final snapshotsAfterRestore = await snapshotRepo.getAllSnapshots();
        expect(snapshotsAfterRestore, hasLength(2));
        expect(snapshotsAfterRestore[1].recordDate, '2026-12-12');
        expect(snapshotsAfterRestore[1].balanceCents, 0);
      },
    );

    test(
      'archiveAccountWithZero skips zero snapshot when effective balance is already zero',
      () async {
        final fixedNow = DateTime(2026, 12, 12, 12, 0);
        final accountId = await accountRepo.createAccount(
          name: '闲置卡',
          category: AssetCategory.liquid,
          iconKey: 'bank',
          accentColor: 0xFF64748B,
          now: fixedNow,
        );

        await accountRepo.archiveAccountWithZero(
          accountId,
          archiveDateKey: '2026-12-12',
          now: fixedNow,
        );

        expect(await snapshotRepo.getAllSnapshots(), isEmpty);
        expect(await snapshotRepo.watchEditLogs(accountId).first, isEmpty);
        final archived = await accountRepo.watchArchivedAccounts().first;
        expect(archived, hasLength(1));
        expect(archived.single.archivedAt, '2026-12-12');
      },
    );

    test(
      'createAccount and archiveAccountWithZero enforce temporal snapshot invariants',
      () async {
        final fixedNow = DateTime(2026, 12, 12, 12, 0);

        await expectLater(
          () => accountRepo.createAccount(
            name: '未来账户',
            category: AssetCategory.liquid,
            iconKey: 'cmb',
            accentColor: 0xFFE60012,
            initialBalanceCents: 10000,
            initialDateKey: '2026-12-13',
            now: fixedNow,
          ),
          throwsArgumentError,
        );
        expect(await accountRepo.getAllAccounts(), isEmpty);

        final accountId = await accountRepo.createAccount(
          name: '活期账户',
          category: AssetCategory.liquid,
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          initialBalanceCents: 100000,
          initialDateKey: '2026-12-10',
          now: fixedNow,
        );

        await expectLater(
          () => accountRepo.archiveAccountWithZero(
            accountId,
            archiveDateKey: '2026-12-13',
            now: fixedNow,
          ),
          throwsArgumentError,
        );

        await expectLater(
          () => accountRepo.archiveAccountWithZero(
            accountId,
            archiveDateKey: '2026-12-09',
            now: fixedNow,
          ),
          throwsArgumentError,
        );

        final active = await accountRepo.watchActiveAccounts().first;
        expect(active, hasLength(1));
        expect(active.single.isArchived, isFalse);
        final snapshots = await snapshotRepo.getAllSnapshots();
        expect(snapshots, hasLength(1));
        expect(snapshots.single.recordDate, '2026-12-10');
        expect(snapshots.single.balanceCents, 100000);
      },
    );

    test(
      'hardDeleteAccount removes account, snapshots, and edit logs',
      () async {
        final fixedNow = DateTime(2026, 12, 12, 15, 0);
        final accountId = await accountRepo.createAccount(
          name: '证券账户',
          category: AssetCategory.investment,
          iconKey: 'stock',
          accentColor: 0xFF10B981,
          initialBalanceCents: 200000,
          initialDateKey: '2026-12-01',
          now: fixedNow,
        );

        await snapshotRepo.upsertDailyBalance(
          accountId: accountId,
          recordDate: '2026-12-12',
          balanceCents: 215000,
          now: fixedNow,
        );

        await accountRepo.hardDeleteAccount(accountId);

        expect(await accountRepo.getAllAccounts(), isEmpty);
        expect(await snapshotRepo.getAllSnapshots(), isEmpty);
        expect(await snapshotRepo.watchEditLogs(accountId).first, isEmpty);
      },
    );

    test('updateAccount and reorderAccounts persist metadata and sortOrder', () async {
      final firstId = await accountRepo.createAccount(
        name: '账户A',
        category: AssetCategory.liquid,
        iconKey: 'cmb',
        accentColor: 0xFF111111,
      );
      final secondId = await accountRepo.createAccount(
        name: '账户B',
        category: AssetCategory.investment,
        iconKey: 'fund',
        accentColor: 0xFF222222,
      );
      final thirdId = await accountRepo.createAccount(
        name: '账户C',
        category: AssetCategory.liability,
        iconKey: 'credit_card',
        accentColor: 0xFF333333,
      );

      await accountRepo.updateAccount(
        id: secondId,
        name: '沪深300基金',
        category: AssetCategory.investment,
        iconKey: 'etf',
        accentColor: 0xFF444444,
      );
      await accountRepo.reorderAccounts([thirdId, firstId, secondId]);

      final active = await accountRepo.watchActiveAccounts().first;
      expect(active.map((a) => a.id).toList(), [thirdId, firstId, secondId]);
      expect(active.map((a) => a.sortOrder).toList(), [0, 1, 2]);
      expect(active[2].name, '沪深300基金');
      expect(active[2].iconKey, 'etf');
      expect(active[2].accentColor, 0xFF444444);
    });

    test(
      'deleteOrUndoEditLog rolls back same-day edits, deletes single-log day snapshots, enforces latest-only order, and restores cleanly',
      () async {
        final accId = await accountRepo.createAccount(
          name: '微信',
          category: AssetCategory.liquid,
          iconKey: 'wechat',
          accentColor: 0xFF07C160,
          initialBalanceCents: 10000,
          initialDateKey: '2026-12-10',
          now: DateTime(2026, 12, 10, 9),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: accId,
          recordDate: '2026-12-12',
          balanceCents: 24300,
          now: DateTime(2026, 12, 12, 9),
        );
        await snapshotRepo.upsertDailyBalance(
          accountId: accId,
          recordDate: '2026-12-12',
          balanceCents: 243000, // typo extra zero
          now: DateTime(2026, 12, 12, 10),
        );

        var logs = await snapshotRepo.watchEditLogs(accId).first;
        expect(logs, hasLength(3));
        final latestLog = logs[0]; // 243000
        final earlierSameDayLog = logs[1]; // 24300
        final dec10Log = logs[2]; // 10000

        // Older same-day log cannot be deleted before newer log.
        await expectLater(
          () => snapshotRepo.deleteOrUndoEditLog(earlierSameDayLog.id),
          throwsStateError,
        );

        // Undo latest same-day edit -> snapshot rolls back to 24300.
        final undone = await snapshotRepo.deleteOrUndoEditLog(latestLog.id);
        expect(undone.deletedWholeDaySnapshot, isFalse);
        expect(undone.restoredBalanceCents, 24300);
        var snaps = await snapshotRepo.getAllSnapshots();
        expect(
          snaps.singleWhere((s) => s.recordDate == '2026-12-12').balanceCents,
          24300,
        );

        // Restore undone edit -> snapshot goes back to 243000.
        await snapshotRepo.restoreDeletedEditLog(undone);
        snaps = await snapshotRepo.getAllSnapshots();
        expect(
          snaps.singleWhere((s) => s.recordDate == '2026-12-12').balanceCents,
          243000,
        );

        // Delete the only log on 2026-12-10 -> removes 2026-12-10 snapshot row.
        final deletedDay = await snapshotRepo.deleteOrUndoEditLog(dec10Log.id);
        expect(deletedDay.deletedWholeDaySnapshot, isTrue);
        expect(deletedDay.restoredBalanceCents, isNull);
        snaps = await snapshotRepo.getAllSnapshots();
        expect(snaps.any((s) => s.recordDate == '2026-12-10'), isFalse);

        // Restore removed day snapshot -> 2026-12-10 row is back.
        await snapshotRepo.restoreDeletedEditLog(deletedDay);
        snaps = await snapshotRepo.getAllSnapshots();
        expect(
          snaps.singleWhere((s) => s.recordDate == '2026-12-10').balanceCents,
          10000,
        );

        logs = await snapshotRepo.watchEditLogs(accId).first;
        expect(logs, hasLength(3));

        // Non-existent log ID throws StateError on preview and delete.
        await expectLater(
          () => snapshotRepo.previewDeleteEditLog('missing-id'),
          throwsStateError,
        );
        await expectLater(
          () => snapshotRepo.deleteOrUndoEditLog('missing-id'),
          throwsStateError,
        );

        // Restoring an undone edit after a newer same-day edit throws StateError
        // instead of clobbering the newer snapshot.
        final undoneLatest = await snapshotRepo.deleteOrUndoEditLog(latestLog.id);
        await snapshotRepo.upsertDailyBalance(
          accountId: accId,
          recordDate: '2026-12-12',
          balanceCents: 99900,
          now: DateTime(2026, 12, 12, 11),
        );
        await expectLater(
          () => snapshotRepo.restoreDeletedEditLog(undoneLatest),
          throwsStateError,
        );
        expect(
          await snapshotRepo.getEffectiveBalanceOn(accId, '2026-12-12'),
          99900,
        );

        // previewDeleteEditLog accurately reports both single-log & multi-log dates.
        final dec10Preview = await snapshotRepo.previewDeleteEditLog(dec10Log.id);
        expect(dec10Preview.isLatestForDate, isTrue);
        expect(dec10Preview.isOnlyLogForDate, isTrue);
        expect(dec10Preview.fallbackBalanceCents, 0);

        final latestNow = (await snapshotRepo.watchEditLogs(accId).first).first;
        final multiPreview =
            await snapshotRepo.previewDeleteEditLog(latestNow.id);
        expect(multiPreview.isLatestForDate, isTrue);
        expect(multiPreview.isOnlyLogForDate, isFalse);
        expect(multiPreview.fallbackBalanceCents, 24300);
      },
    );
  });
}
