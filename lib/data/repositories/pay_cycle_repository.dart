import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

const Object _unset = Object();

/// User configuration for generating scheduled payday cycles.
final class PaydayConfig {
  const PaydayConfig({
    this.paydayEnabled = false,
    this.paydayDay,
    this.isLastDay = false,
    this.shiftWeekendToFriday = true,
    this.defaultSalaryCents,
  });

  final bool paydayEnabled;

  /// Fixed day of month (`1..28`), or `null` when [isLastDay] is `true`.
  final int? paydayDay;

  /// When `true`, schedules payday on the last calendar day of each month.
  final bool isLastDay;

  /// When `true`, shifts Saturday/Sunday paydays back to Friday.
  final bool shiftWeekendToFriday;

  /// Optional default salary amount in non-negative integer cents.
  final int? defaultSalaryCents;

  PaydayConfig copyWith({
    bool? paydayEnabled,
    Object? paydayDay = _unset,
    bool? isLastDay,
    bool? shiftWeekendToFriday,
    Object? defaultSalaryCents = _unset,
  }) {
    return PaydayConfig(
      paydayEnabled: paydayEnabled ?? this.paydayEnabled,
      paydayDay:
          identical(paydayDay, _unset) ? this.paydayDay : paydayDay as int?,
      isLastDay: isLastDay ?? this.isLastDay,
      shiftWeekendToFriday: shiftWeekendToFriday ?? this.shiftWeekendToFriday,
      defaultSalaryCents: identical(defaultSalaryCents, _unset)
          ? this.defaultSalaryCents
          : defaultSalaryCents as int?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PaydayConfig &&
        other.paydayEnabled == paydayEnabled &&
        other.paydayDay == paydayDay &&
        other.isLastDay == isLastDay &&
        other.shiftWeekendToFriday == shiftWeekendToFriday &&
        other.defaultSalaryCents == defaultSalaryCents;
  }

  @override
  int get hashCode => Object.hash(
        paydayEnabled,
        paydayDay,
        isLastDay,
        shiftWeekendToFriday,
        defaultSalaryCents,
      );

  @override
  String toString() =>
      'PaydayConfig(paydayEnabled: $paydayEnabled, paydayDay: $paydayDay, '
      'isLastDay: $isLastDay, shiftWeekendToFriday: $shiftWeekendToFriday, '
      'defaultSalaryCents: $defaultSalaryCents)';
}

/// Repository managing payday configuration, persisted pay cycles, and adjustments.
class PayCycleRepository {
  PayCycleRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  static const String _keyPaydayEnabled = 'payday_enabled';
  static const String _keyPaydayDay = 'payday_day';
  static const String _keyIsLastDay = 'payday_is_last_day';
  static const String _keyShiftWeekend = 'payday_shift_weekend_to_friday';
  static const String _keyDefaultSalaryCents = 'payday_default_salary_cents';

  static const List<String> _configKeys = [
    _keyPaydayEnabled,
    _keyPaydayDay,
    _keyIsLastDay,
    _keyShiftWeekend,
    _keyDefaultSalaryCents,
  ];

  final AppDatabase _db;
  final Uuid _uuid;

  Future<PaydayConfig> getConfig() async {
    final rows = await (_db.select(_db.appSettings)
          ..where((t) => t.key.isIn(_configKeys)))
        .get();
    return _decodeConfig(rows);
  }

  Stream<PaydayConfig> watchConfig() {
    return (_db.select(_db.appSettings)..where((t) => t.key.isIn(_configKeys)))
        .watch()
        .map(_decodeConfig);
  }

  Future<void> saveConfig(PaydayConfig config) async {
    if (config.paydayEnabled && !config.isLastDay && config.paydayDay == null) {
      throw ArgumentError.value(
        config.paydayDay,
        'paydayDay',
        'paydayDay is required when paydayEnabled is true and isLastDay is false',
      );
    }
    if (!config.isLastDay &&
        config.paydayDay != null &&
        (config.paydayDay! < 1 || config.paydayDay! > 28)) {
      throw ArgumentError.value(
        config.paydayDay,
        'paydayDay',
        'paydayDay must be between 1 and 28',
      );
    }
    if (config.defaultSalaryCents != null && config.defaultSalaryCents! < 0) {
      throw ArgumentError.value(
        config.defaultSalaryCents,
        'defaultSalaryCents',
        'defaultSalaryCents cannot be negative',
      );
    }

    final normalizedDay = config.isLastDay ? null : config.paydayDay;

    await _db.transaction(() async {
      await _upsertSetting(_keyPaydayEnabled, config.paydayEnabled.toString());
      await _upsertSetting(_keyIsLastDay, config.isLastDay.toString());
      await _upsertSetting(
        _keyShiftWeekend,
        config.shiftWeekendToFriday.toString(),
      );

      if (normalizedDay != null) {
        await _upsertSetting(_keyPaydayDay, normalizedDay.toString());
      } else {
        await _deleteSetting(_keyPaydayDay);
      }

      if (config.defaultSalaryCents != null) {
        await _upsertSetting(
          _keyDefaultSalaryCents,
          config.defaultSalaryCents.toString(),
        );
      } else {
        await _deleteSetting(_keyDefaultSalaryCents);
      }
    });
  }

  Future<PayCycleRow?> getCycle(String cycleKey) {
    return (_db.select(_db.payCycles)
          ..where((t) => t.cycleKey.equals(cycleKey)))
        .getSingleOrNull();
  }

  Future<List<PayCycleRow>> getAllCycles() {
    return (_db.select(_db.payCycles)
          ..orderBy([
            (t) => OrderingTerm.asc(t.startDate),
            (t) => OrderingTerm.asc(t.cycleKey),
          ]))
        .get();
  }

  Stream<List<PayCycleRow>> watchAllCycles() {
    return (_db.select(_db.payCycles)
          ..orderBy([
            (t) => OrderingTerm.asc(t.startDate),
            (t) => OrderingTerm.asc(t.cycleKey),
          ]))
        .watch();
  }

  Future<void> upsertCycle(PayCycleRow cycle) async {
    DateKey.parse(cycle.startDate);
    DateKey.parse(cycle.endDate);
    if (DateKey.isAfter(cycle.startDate, cycle.endDate)) {
      throw ArgumentError.value(
        cycle.startDate,
        'startDate',
        'Cycle startDate cannot be after endDate',
      );
    }

    await _db.into(_db.payCycles).insertOnConflictUpdate(cycle);
  }

  Future<void> overrideCycleStartDate({
    required String cycleKey,
    required String newStartDate,
  }) async {
    DateKey.parse(newStartDate);

    await _db.transaction(() async {
      final cycles = await getAllCycles();
      final targetIndex = cycles.indexWhere((c) => c.cycleKey == cycleKey);
      if (targetIndex == -1) {
        throw StateError('Pay cycle not found: $cycleKey');
      }

      final target = cycles[targetIndex];
      if (DateKey.isAfter(newStartDate, target.endDate)) {
        throw ArgumentError.value(
          newStartDate,
          'newStartDate',
          'newStartDate cannot be after cycle endDate ${target.endDate}',
        );
      }

      PayCycleRow? previousToStitch;
      String? stitchedEndDate;
      if (targetIndex > 0) {
        final candidatePrev = cycles[targetIndex - 1];
        final prevDayBeforeNewStart = DateKey.addDays(newStartDate, -1);
        final isContiguous =
            candidatePrev.endDate == DateKey.addDays(target.startDate, -1);
        final expectedPrevKey = _previousMonthCycleKey(cycleKey);
        final isAdjacentCycle =
            isContiguous ||
            (expectedPrevKey != null &&
                candidatePrev.cycleKey == expectedPrevKey);

        if (isAdjacentCycle) {
          if (DateKey.isAfter(candidatePrev.startDate, prevDayBeforeNewStart)) {
            throw ArgumentError.value(
              newStartDate,
              'newStartDate',
              'newStartDate would invert previous cycle ${candidatePrev.cycleKey}',
            );
          }
          previousToStitch = candidatePrev;
          stitchedEndDate = prevDayBeforeNewStart;
        } else if (DateKey.isAfter(
          candidatePrev.endDate,
          prevDayBeforeNewStart,
        )) {
          throw ArgumentError.value(
            newStartDate,
            'newStartDate',
            'newStartDate overlaps earlier cycle ${candidatePrev.cycleKey}',
          );
        }
      }

      if (previousToStitch != null && stitchedEndDate != null) {
        await (_db.update(_db.payCycles)
              ..where((t) => t.cycleKey.equals(previousToStitch!.cycleKey)))
            .write(PayCyclesCompanion(endDate: Value(stitchedEndDate)));
      }

      await (_db.update(_db.payCycles)
            ..where((t) => t.cycleKey.equals(cycleKey)))
          .write(
        PayCyclesCompanion(
          startDate: Value(newStartDate),
          isManualOverride: const Value(true),
        ),
      );
    });
  }

  Stream<List<CycleAdjustmentRow>> watchAdjustments(String cycleKey) {
    return (_db.select(_db.cycleAdjustments)
          ..where((t) => t.cycleKey.equals(cycleKey))
          ..orderBy([
            (t) => OrderingTerm.asc(t.recordDate),
            (t) => OrderingTerm.asc(t.createdAt),
            (_) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
          ]))
        .watch();
  }

  Future<List<CycleAdjustmentRow>> getAllAdjustments() {
    return (_db.select(_db.cycleAdjustments)
          ..orderBy([
            (t) => OrderingTerm.asc(t.recordDate),
            (t) => OrderingTerm.asc(t.createdAt),
            (_) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
          ]))
        .get();
  }

  Future<String> addAdjustment({
    String? cycleKey,
    required String recordDate,
    required AdjustmentType type,
    required int amountCents,
    String? label,
    DateTime? now,
  }) async {
    DateKey.parse(recordDate);
    if (amountCents < 0) {
      throw ArgumentError.value(
        amountCents,
        'amountCents',
        'Adjustment amount cannot be negative',
      );
    }

    final id = _uuid.v4();
    final createdAt = DateKey.formatUtcTimestamp(now ?? DateTime.now());

    await _db.into(_db.cycleAdjustments).insert(
          CycleAdjustmentsCompanion.insert(
            id: id,
            cycleKey: Value(cycleKey),
            recordDate: recordDate,
            type: type.storageValue,
            amountCents: amountCents,
            label: Value(label),
            createdAt: createdAt,
          ),
        );

    return id;
  }

  Future<void> deleteAdjustment(String id) async {
    await (_db.delete(_db.cycleAdjustments)..where((t) => t.id.equals(id)))
        .go();
  }

  PaydayConfig _decodeConfig(List<AppSettingRow> rows) {
    final map = <String, String>{for (final row in rows) row.key: row.value};
    final isLastDay = map[_keyIsLastDay] == 'true';
    final rawDay = map[_keyPaydayDay];
    final candidateDay =
        isLastDay || rawDay == null ? null : int.tryParse(rawDay);
    final parsedDay =
        (candidateDay != null && candidateDay >= 1 && candidateDay <= 28)
            ? candidateDay
            : null;
    final rawSalary = map[_keyDefaultSalaryCents];
    final candidateSalary = rawSalary == null ? null : int.tryParse(rawSalary);
    final parsedSalary =
        (candidateSalary != null && candidateSalary >= 0) ? candidateSalary : null;
    final paydayEnabled =
        map[_keyPaydayEnabled] == 'true' && (isLastDay || parsedDay != null);

    return PaydayConfig(
      paydayEnabled: paydayEnabled,
      paydayDay: parsedDay,
      isLastDay: isLastDay,
      shiftWeekendToFriday: map[_keyShiftWeekend] != 'false',
      defaultSalaryCents: parsedSalary,
    );
  }

  Future<void> _upsertSetting(String key, String value) {
    return _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<void> _deleteSetting(String key) {
    return (_db.delete(_db.appSettings)..where((t) => t.key.equals(key))).go();
  }

  static final RegExp _cycleKeyPattern = RegExp(r'^(\d{4})-(\d{2})$');

  static String? _previousMonthCycleKey(String cycleKey) {
    final match = _cycleKeyPattern.firstMatch(cycleKey);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    if (month < 1 || month > 12) return null;
    final prevYear = month == 1 ? year - 1 : year;
    final prevMonth = month == 1 ? 12 : month - 1;
    return '${prevYear.toString().padLeft(4, '0')}-'
        '${prevMonth.toString().padLeft(2, '0')}';
  }
}
