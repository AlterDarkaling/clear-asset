import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Optional dated non-expense exclusion recorded atomically alongside a daily
/// balance update in [SnapshotRepository.upsertDailyBalance].
final class BalanceExclusionInput {
  const BalanceExclusionInput({
    required this.type,
    required this.amountCents,
    this.label,
  });

  final AdjustmentType type;
  final int amountCents;
  final String? label;
}

/// Captures what changed during [SnapshotRepository.deleteOrUndoEditLog] so the
/// caller can show an accurate message and offer 1-tap undo restoration.
final class DeletedEditLogResult {
  const DeletedEditLogResult({
    required this.deletedLog,
    required this.previousSnapshot,
    required this.restoredBalanceCents,
    required this.deletedWholeDaySnapshot,
    required this.expectedPrecedingLogId,
    this.deletedAdjustments = const [],
  });

  final BalanceEditLogRow deletedLog;
  final BalanceSnapshotRow? previousSnapshot;

  /// Rolled-back balance in cents when an earlier edit exists on the same date,
  /// or `null` when the entire date snapshot row was removed.
  final int? restoredBalanceCents;
  final bool deletedWholeDaySnapshot;

  /// ID of the previous remaining edit log on the same `(accountId, recordDate)`,
  /// or `null` when [deletedLog] was the only log on that date.
  final String? expectedPrecedingLogId;

  /// Dated exclusion rows on `deletedLog.recordDate` that were optionally
  /// deleted together and can be restored atomically on undo.
  final List<CycleAdjustmentRow> deletedAdjustments;
}

/// Full-DB preview computed before showing the delete/undo confirmation dialog
/// so UI wording and fallback amount never drift when `watchEditLogs` is capped.
final class DeleteEditLogPreview {
  const DeleteEditLogPreview({
    required this.isLatestForDate,
    required this.isOnlyLogForDate,
    required this.fallbackBalanceCents,
    this.sameDayAdjustments = const [],
  });

  final bool isLatestForDate;
  final bool isOnlyLogForDate;
  final int fallbackBalanceCents;
  final List<CycleAdjustmentRow> sameDayAdjustments;
}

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
    BalanceExclusionInput? exclusion,
    DateTime? now,
  }) async {
    if (balanceCents < 0) {
      throw ArgumentError.value(
        balanceCents,
        'balanceCents',
        'Balance cannot be negative',
      );
    }
    if (exclusion != null && exclusion.amountCents <= 0) {
      throw ArgumentError.value(
        exclusion.amountCents,
        'exclusion.amountCents',
        'Exclusion amount must be positive',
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

      if (exclusion != null) {
        final trimmedLabel = exclusion.label?.trim();
        await _db.into(_db.cycleAdjustments).insert(
              CycleAdjustmentsCompanion.insert(
                id: _uuid.v4(),
                cycleKey: const Value(null),
                recordDate: recordDate,
                type: exclusion.type.storageValue,
                amountCents: exclusion.amountCents,
                label: Value(
                  trimmedLabel == null || trimmedLabel.isEmpty
                      ? null
                      : trimmedLabel,
                ),
                createdAt: timestamp,
              ),
            );
      }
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

  /// Computes an exact full-DB preview of deleting/undoing [logId].
  ///
  /// Throws [StateError] if [logId] no longer exists.
  Future<DeleteEditLogPreview> previewDeleteEditLog(String logId) async {
    return _db.transaction(() async {
      final target = await (_db.select(_db.balanceEditLogs)
            ..where((t) => t.id.equals(logId)))
          .getSingleOrNull();
      if (target == null) {
        throw StateError('未找到该变动记录');
      }

      final sameDayLogs = await (_db.select(_db.balanceEditLogs)
            ..where(
              (t) =>
                  t.accountId.equals(target.accountId) &
                  t.recordDate.equals(target.recordDate),
            )
            ..orderBy([
              (t) => OrderingTerm.desc(t.editedAt),
              (_) => OrderingTerm.desc(const CustomExpression<int>('rowid')),
            ]))
          .get();

      final isLatestForDate =
          sameDayLogs.isNotEmpty && sameDayLogs.first.id == target.id;
      final isOnlyLogForDate = sameDayLogs.length == 1;

      final int fallbackBalanceCents;
      if (isOnlyLogForDate) {
        final priorSnapshot = await (_db.select(_db.balanceSnapshots)
              ..where(
                (t) =>
                    t.accountId.equals(target.accountId) &
                    t.recordDate.isSmallerThanValue(target.recordDate),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.recordDate)])
              ..limit(1))
            .getSingleOrNull();
        fallbackBalanceCents = priorSnapshot?.balanceCents ?? 0;
      } else {
        fallbackBalanceCents = sameDayLogs.length > 1 ? sameDayLogs[1].newCents : 0;
      }

      final sameDayAdjustments = await (_db.select(_db.cycleAdjustments)
            ..where((t) => t.recordDate.equals(target.recordDate))
            ..orderBy([
              (t) => OrderingTerm.asc(t.createdAt),
              (_) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
            ]))
          .get();

      return DeleteEditLogPreview(
        isLatestForDate: isLatestForDate,
        isOnlyLogForDate: isOnlyLogForDate,
        fallbackBalanceCents: fallbackBalanceCents,
        sameDayAdjustments: sameDayAdjustments,
      );
    });
  }

  /// Returns the carried-forward balance in cents for [accountId] on [dateKey]
  /// (`recordDate <= dateKey`), or `0` if none exists.
  Future<int> getEffectiveBalanceOn(String accountId, String dateKey) async {
    final snap = await (_db.select(_db.balanceSnapshots)
          ..where(
            (t) =>
                t.accountId.equals(accountId) &
                t.recordDate.isSmallerOrEqualValue(dateKey),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.recordDate)])
          ..limit(1))
        .getSingleOrNull();
    return snap?.balanceCents ?? 0;
  }

  /// Deletes the latest edit log for its `(accountId, recordDate)` pair.
  ///
  /// - If it is the only log on that date, removes the date's row from
  ///   `balance_snapshots` so subsequent valuations carry forward the prior
  ///   date's balance.
  /// - If earlier edits remain on the same date, rolls `balance_snapshots` back
  ///   to the previous remaining log's `newCents` and `editedAt`.
  ///
  /// Throws [StateError] when the log does not exist or when a newer edit log
  /// exists on the same `(accountId, recordDate)`.
  Future<DeletedEditLogResult> deleteOrUndoEditLog(
    String logId, {
    bool deleteSameDayAdjustments = false,
  }) async {
    return _db.transaction(() async {
      final target = await (_db.select(_db.balanceEditLogs)
            ..where((t) => t.id.equals(logId)))
          .getSingleOrNull();
      if (target == null) {
        throw StateError('未找到该变动记录');
      }

      final sameDayLogs = await (_db.select(_db.balanceEditLogs)
            ..where(
              (t) =>
                  t.accountId.equals(target.accountId) &
                  t.recordDate.equals(target.recordDate),
            )
            ..orderBy([
              (t) => OrderingTerm.desc(t.editedAt),
              (_) => OrderingTerm.desc(const CustomExpression<int>('rowid')),
            ]))
          .get();

      if (sameDayLogs.isEmpty || sameDayLogs.first.id != target.id) {
        throw StateError('同一天存在较新的修改，请先撤销该日较新的记录');
      }

      final previousSnapshot = await (_db.select(_db.balanceSnapshots)
            ..where(
              (t) =>
                  t.accountId.equals(target.accountId) &
                  t.recordDate.equals(target.recordDate),
            ))
          .getSingleOrNull();

      var deletedAdjustments = const <CycleAdjustmentRow>[];
      if (deleteSameDayAdjustments) {
        deletedAdjustments = await (_db.select(_db.cycleAdjustments)
              ..where((t) => t.recordDate.equals(target.recordDate))
              ..orderBy([
                (t) => OrderingTerm.asc(t.createdAt),
                (_) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
              ]))
            .get();
        if (deletedAdjustments.isNotEmpty) {
          await (_db.delete(_db.cycleAdjustments)
                ..where((t) => t.recordDate.equals(target.recordDate)))
              .go();
        }
      }

      await (_db.delete(_db.balanceEditLogs)
            ..where((t) => t.id.equals(target.id)))
          .go();

      if (sameDayLogs.length == 1) {
        await (_db.delete(_db.balanceSnapshots)
              ..where(
                (t) =>
                    t.accountId.equals(target.accountId) &
                    t.recordDate.equals(target.recordDate),
              ))
            .go();
        return DeletedEditLogResult(
          deletedLog: target,
          previousSnapshot: previousSnapshot,
          restoredBalanceCents: null,
          deletedWholeDaySnapshot: true,
          expectedPrecedingLogId: null,
          deletedAdjustments: deletedAdjustments,
        );
      }

      final fallbackLog = sameDayLogs[1];
      await _db.into(_db.balanceSnapshots).insertOnConflictUpdate(
            BalanceSnapshotsCompanion.insert(
              accountId: target.accountId,
              recordDate: target.recordDate,
              balanceCents: fallbackLog.newCents,
              updatedAt: fallbackLog.editedAt,
            ),
          );
      return DeletedEditLogResult(
        deletedLog: target,
        previousSnapshot: previousSnapshot,
        restoredBalanceCents: fallbackLog.newCents,
        deletedWholeDaySnapshot: false,
        expectedPrecedingLogId: fallbackLog.id,
        deletedAdjustments: deletedAdjustments,
      );
    });
  }

  /// Restores a log and snapshot previously removed by [deleteOrUndoEditLog].
  ///
  /// Throws [StateError] if a newer edit log has already been recorded on the
  /// same `(accountId, recordDate)` so stale data cannot overwrite it.
  Future<void> restoreDeletedEditLog(DeletedEditLogResult result) async {
    await _db.transaction(() async {
      final log = result.deletedLog;
      final latestExisting = await (_db.select(_db.balanceEditLogs)
            ..where(
              (t) =>
                  t.accountId.equals(log.accountId) &
                  t.recordDate.equals(log.recordDate),
            )
            ..orderBy([
              (t) => OrderingTerm.desc(t.editedAt),
              (_) => OrderingTerm.desc(const CustomExpression<int>('rowid')),
            ])
            ..limit(1))
          .getSingleOrNull();
      if (latestExisting != null &&
          (latestExisting.editedAt.compareTo(log.editedAt) > 0 ||
              latestExisting.id != result.expectedPrecedingLogId)) {
        throw StateError('该日期已有较新的修改，无法直接撤销旧记录');
      }

      await _db.into(_db.balanceEditLogs).insertOnConflictUpdate(
            BalanceEditLogsCompanion.insert(
              id: log.id,
              accountId: log.accountId,
              recordDate: log.recordDate,
              previousCents: log.previousCents,
              newCents: log.newCents,
              editedAt: log.editedAt,
              note: Value(log.note),
            ),
          );
      final prevSnap = result.previousSnapshot;
      if (prevSnap != null) {
        await _db.into(_db.balanceSnapshots).insertOnConflictUpdate(
              BalanceSnapshotsCompanion.insert(
                accountId: prevSnap.accountId,
                recordDate: prevSnap.recordDate,
                balanceCents: prevSnap.balanceCents,
                updatedAt: prevSnap.updatedAt,
              ),
            );
      }
      for (final adj in result.deletedAdjustments) {
        await _db.into(_db.cycleAdjustments).insertOnConflictUpdate(
              CycleAdjustmentsCompanion.insert(
                id: adj.id,
                cycleKey: Value(adj.cycleKey),
                recordDate: adj.recordDate,
                type: adj.type,
                amountCents: adj.amountCents,
                label: Value(adj.label),
                createdAt: adj.createdAt,
              ),
            );
      }
    });
  }
}
