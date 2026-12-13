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
class CycleAdjustments extends Table {
  TextColumn get id => text()();
  TextColumn get cycleKey =>
      text().references(PayCycles, #cycleKey, onDelete: KeyAction.cascade)();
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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(accounts, accounts.includeInTotal);
          }
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
