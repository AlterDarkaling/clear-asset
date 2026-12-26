import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@DataClassName('AccountRow')
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get category => text()();
  TextColumn get iconKey => text()();
  IntColumn get accentColor => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get includeInTotal => boolean().withDefault(const Constant(true))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  TextColumn get archivedAt => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('BalanceSnapshotRow')
class BalanceSnapshots extends Table {
  TextColumn get accountId =>
      text().references(Accounts, #id, onDelete: KeyAction.cascade)();
  TextColumn get recordDate => text()();
  IntColumn get balanceCents => integer()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {accountId, recordDate};
}

@DataClassName('BalanceEditLogRow')
@TableIndex(
  name: 'idx_balance_edit_logs_account_edited',
  columns: {#accountId, #editedAt},
)
@TableIndex(
  name: 'idx_balance_edit_logs_account_date_edited',
  columns: {#accountId, #recordDate, #editedAt},
)
class BalanceEditLogs extends Table {
  TextColumn get id => text()();
  TextColumn get accountId =>
      text().references(Accounts, #id, onDelete: KeyAction.cascade)();
  TextColumn get recordDate => text()();
  IntColumn get previousCents => integer()();
  IntColumn get newCents => integer()();
  TextColumn get editedAt => text()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PayCycleRow')
class PayCycles extends Table {
  TextColumn get cycleKey => text()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text()();
  BoolColumn get isManualOverride =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {cycleKey};
}

@DataClassName('CycleAdjustmentRow')
@TableIndex(
  name: 'idx_cycle_adjustments_date_created',
  columns: {#recordDate, #createdAt},
)
class CycleAdjustments extends Table {
  TextColumn get id => text()();
  TextColumn get cycleKey => text().nullable()();
  TextColumn get recordDate => text()();
  TextColumn get type => text()();
  IntColumn get amountCents => integer()();
  TextColumn get label => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Accounts,
    BalanceSnapshots,
    BalanceEditLogs,
    PayCycles,
    CycleAdjustments,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.defaults() : super(driftDatabase(name: 'clear_asset'));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(accounts, accounts.includeInTotal);
          }
          if (from < 3) {
            await m.createIndex(idxBalanceEditLogsAccountEdited);
            await m.createIndex(idxBalanceEditLogsAccountDateEdited);
          }
          if (from < 4) {
            await customStatement('''
              CREATE TABLE cycle_adjustments_new (
                id TEXT NOT NULL PRIMARY KEY,
                cycle_key TEXT,
                record_date TEXT NOT NULL,
                type TEXT NOT NULL,
                amount_cents INTEGER NOT NULL,
                label TEXT,
                created_at TEXT NOT NULL
              )
            ''');
            await customStatement('''
              INSERT INTO cycle_adjustments_new (
                id, cycle_key, record_date, type, amount_cents, label, created_at
              )
              SELECT
                ca.id,
                ca.cycle_key,
                COALESCE(
                  (SELECT pc.start_date FROM pay_cycles pc WHERE pc.cycle_key = ca.cycle_key),
                  CASE
                    WHEN ca.created_at GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*'
                      THEN substr(ca.created_at, 1, 10)
                    ELSE '2000-01-01'
                  END
                ),
                ca.type,
                ca.amount_cents,
                ca.label,
                ca.created_at
              FROM cycle_adjustments ca
            ''');
            await customStatement('DROP TABLE cycle_adjustments');
            await customStatement(
              'ALTER TABLE cycle_adjustments_new RENAME TO cycle_adjustments',
            );
            await m.createIndex(idxCycleAdjustmentsDateCreated);
          }
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
