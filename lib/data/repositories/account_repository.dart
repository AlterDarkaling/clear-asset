import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Repository managing account metadata, ordering, archival, and hard deletion.
class AccountRepository {
  AccountRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  Stream<List<AccountRow>> watchActiveAccounts() {
    return (_db.select(_db.accounts)
          ..where((t) => t.isArchived.equals(false))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<AccountRow>> watchArchivedAccounts() {
    return (_db.select(_db.accounts)
          ..where((t) => t.isArchived.equals(true))
          ..orderBy([
            (t) => OrderingTerm.desc(t.archivedAt),
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<AccountRow>> getAllAccounts() {
    return (_db.select(_db.accounts)
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Future<String> createAccount({
    required String name,
    required AssetCategory category,
    required String iconKey,
    required int accentColor,
    bool includeInTotal = true,
    int initialBalanceCents = 0,
    String? initialDateKey,
    DateTime? now,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Account name cannot be empty');
    }
    if (initialBalanceCents < 0) {
      throw ArgumentError.value(
        initialBalanceCents,
        'initialBalanceCents',
        'Initial balance cannot be negative',
      );
    }
    final effectiveNow = now ?? DateTime.now();
    final todayKey = DateKey.today(now: effectiveNow);
    if (initialDateKey != null && DateKey.isAfter(initialDateKey, todayKey)) {
      throw ArgumentError.value(
        initialDateKey,
        'initialDateKey',
        'Initial snapshot date cannot be after $todayKey',
      );
    }

    final timestamp = DateKey.formatUtcTimestamp(effectiveNow);
    final accountId = _uuid.v4();

    await _db.transaction(() async {
      final maxOrderExpr = _db.accounts.sortOrder.max();
      final maxOrderRow = await (_db.selectOnly(_db.accounts)
            ..addColumns([maxOrderExpr]))
          .getSingleOrNull();
      final nextSortOrder = (maxOrderRow?.read(maxOrderExpr) ?? -1) + 1;

      await _db.into(_db.accounts).insert(
            AccountsCompanion.insert(
              id: accountId,
              name: trimmedName,
              category: category.storageValue,
              iconKey: iconKey,
              accentColor: accentColor,
              sortOrder: Value(nextSortOrder),
              includeInTotal: Value(includeInTotal),
              isArchived: const Value(false),
              archivedAt: const Value(null),
              createdAt: timestamp,
            ),
          );

      if (initialBalanceCents > 0 || initialDateKey != null) {
        final recordDate = initialDateKey ?? DateKey.today(now: effectiveNow);
        await _db.into(_db.balanceSnapshots).insertOnConflictUpdate(
              BalanceSnapshotsCompanion.insert(
                accountId: accountId,
                recordDate: recordDate,
                balanceCents: initialBalanceCents,
                updatedAt: timestamp,
              ),
            );
        await _db.into(_db.balanceEditLogs).insert(
              BalanceEditLogsCompanion.insert(
                id: _uuid.v4(),
                accountId: accountId,
                recordDate: recordDate,
                previousCents: 0,
                newCents: initialBalanceCents,
                editedAt: timestamp,
                note: const Value('创建账户'),
              ),
            );
      }
    });

    return accountId;
  }

  Future<void> updateAccount({
    required String id,
    required String name,
    required AssetCategory category,
    required String iconKey,
    required int accentColor,
    bool? includeInTotal,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Account name cannot be empty');
    }

    await (_db.update(_db.accounts)..where((t) => t.id.equals(id))).write(
      AccountsCompanion(
        name: Value(trimmedName),
        category: Value(category.storageValue),
        iconKey: Value(iconKey),
        accentColor: Value(accentColor),
        includeInTotal:
            includeInTotal == null ? const Value.absent() : Value(includeInTotal),
      ),
    );
  }

  Future<void> reorderAccounts(List<String> orderedIds) async {
    await _db.transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (_db.update(_db.accounts)
              ..where((t) => t.id.equals(orderedIds[i])))
            .write(AccountsCompanion(sortOrder: Value(i)));
      }
    });
  }

  Future<void> archiveAccountWithZero(
    String id, {
    required String archiveDateKey,
    DateTime? now,
  }) async {
    final effectiveNow = now ?? DateTime.now();
    final todayKey = DateKey.today(now: effectiveNow);
    if (DateKey.isAfter(archiveDateKey, todayKey)) {
      throw ArgumentError.value(
        archiveDateKey,
        'archiveDateKey',
        'Archive date cannot be after $todayKey',
      );
    }

    final timestamp = DateKey.formatUtcTimestamp(effectiveNow);

    await _db.transaction(() async {
      final laterSnapshot = await (_db.select(_db.balanceSnapshots)
            ..where(
              (t) =>
                  t.accountId.equals(id) &
                  t.recordDate.isBiggerThanValue(archiveDateKey),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.recordDate)])
            ..limit(1))
          .getSingleOrNull();
      if (laterSnapshot != null) {
        throw ArgumentError.value(
          archiveDateKey,
          'archiveDateKey',
          'Cannot archive on $archiveDateKey because a later snapshot exists on ${laterSnapshot.recordDate}',
        );
      }

      final priorSnapshot = await (_db.select(_db.balanceSnapshots)
            ..where(
              (t) =>
                  t.accountId.equals(id) &
                  t.recordDate.isSmallerOrEqualValue(archiveDateKey),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.recordDate)])
            ..limit(1))
          .getSingleOrNull();

      final currentBalance = priorSnapshot?.balanceCents ?? 0;
      if (currentBalance != 0) {
        await _db.into(_db.balanceSnapshots).insertOnConflictUpdate(
              BalanceSnapshotsCompanion.insert(
                accountId: id,
                recordDate: archiveDateKey,
                balanceCents: 0,
                updatedAt: timestamp,
              ),
            );
        await _db.into(_db.balanceEditLogs).insert(
              BalanceEditLogsCompanion.insert(
                id: _uuid.v4(),
                accountId: id,
                recordDate: archiveDateKey,
                previousCents: currentBalance,
                newCents: 0,
                editedAt: timestamp,
                note: const Value('归档清零'),
              ),
            );
      }

      await (_db.update(_db.accounts)..where((t) => t.id.equals(id))).write(
        AccountsCompanion(
          isArchived: const Value(true),
          archivedAt: Value(archiveDateKey),
        ),
      );
    });
  }

  Future<void> restoreAccount(String id) async {
    await (_db.update(_db.accounts)..where((t) => t.id.equals(id))).write(
      const AccountsCompanion(
        isArchived: Value(false),
        archivedAt: Value(null),
      ),
    );
  }

  Future<void> hardDeleteAccount(String id) async {
    await _db.transaction(() async {
      await (_db.delete(_db.balanceSnapshots)
            ..where((t) => t.accountId.equals(id)))
          .go();
      await (_db.delete(_db.balanceEditLogs)
            ..where((t) => t.accountId.equals(id)))
          .go();
      await (_db.delete(_db.accounts)..where((t) => t.id.equals(id))).go();
    });
  }
}
