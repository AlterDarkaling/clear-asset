import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Repository managing daily account balance snapshots and append-only edit logs.
class SnapshotRepository {
  SnapshotRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  Future<void> upsertDailyBalance({
    required String accountId,
    required String recordDate,
    required int balanceCents,
    String? note,
    DateTime? now,
  }) async {
    if (balanceCents < 0) {
      throw ArgumentError.value(
        balanceCents,
        'balanceCents',
        'Balance cannot be negative',
      );
    }

    final effectiveNow = now ?? DateTime.now();
    final todayKey = DateKey.today(now: effectiveNow);
    if (DateKey.isAfter(recordDate, todayKey)) {
      throw ArgumentError.value(
        recordDate,
        'recordDate',
        'Cannot record balance for a future date after $todayKey',
      );
    }

    final timestamp = DateKey.formatUtcTimestamp(effectiveNow);

    await _db.transaction(() async {
      final priorSnapshot = await (_db.select(_db.balanceSnapshots)
            ..where(
              (t) =>
                  t.accountId.equals(accountId) &
                  t.recordDate.isSmallerOrEqualValue(recordDate),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.recordDate)])
            ..limit(1))
          .getSingleOrNull();

      final previousCents = priorSnapshot?.balanceCents ?? 0;

      await _db.into(_db.balanceSnapshots).insertOnConflictUpdate(
            BalanceSnapshotsCompanion.insert(
              accountId: accountId,
              recordDate: recordDate,
              balanceCents: balanceCents,
              updatedAt: timestamp,
            ),
          );

      await _db.into(_db.balanceEditLogs).insert(
            BalanceEditLogsCompanion.insert(
              id: _uuid.v4(),
              accountId: accountId,
              recordDate: recordDate,
              previousCents: previousCents,
              newCents: balanceCents,
              editedAt: timestamp,
              note: Value(note),
            ),
          );
    });
  }

  Stream<List<BalanceSnapshotRow>> watchAllSnapshots() {
    return (_db.select(_db.balanceSnapshots)
          ..orderBy([
            (t) => OrderingTerm.asc(t.recordDate),
            (t) => OrderingTerm.asc(t.accountId),
          ]))
        .watch();
  }

  Future<List<BalanceSnapshotRow>> getAllSnapshots() {
    return (_db.select(_db.balanceSnapshots)
          ..orderBy([
            (t) => OrderingTerm.asc(t.recordDate),
            (t) => OrderingTerm.asc(t.accountId),
          ]))
        .get();
  }

  Stream<List<BalanceEditLogRow>> watchEditLogs(
    String accountId, {
    int limit = 30,
  }) {
    return (_db.select(_db.balanceEditLogs)
          ..where((t) => t.accountId.equals(accountId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.editedAt),
            (_) => OrderingTerm.desc(const CustomExpression<int>('rowid')),
          ])
          ..limit(limit))
        .watch();
  }
}
