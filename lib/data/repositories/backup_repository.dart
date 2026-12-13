import 'dart:convert';

import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/valuation_engine.dart';
import 'package:drift/drift.dart';

/// Exception thrown when a JSON backup fails structural, semantic, or
/// referential integrity validation before restoring into SQLite.
final class BackupValidationException implements Exception {
  const BackupValidationException(this.message);

  final String message;

  @override
  String toString() => 'BackupValidationException: $message';
}

/// Summary metadata extracted from a validated ClearAsset JSON backup.
final class BackupSummary {
  const BackupSummary({
    required this.schemaVersion,
    required this.exportedAt,
    required this.accountCount,
    required this.snapshotCount,
    required this.editLogCount,
    required this.payCycleCount,
    required this.adjustmentCount,
    required this.settingCount,
  });

  final int schemaVersion;
  final String exportedAt;
  final int accountCount;
  final int snapshotCount;
  final int editLogCount;
  final int payCycleCount;
  final int adjustmentCount;
  final int settingCount;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BackupSummary &&
        other.schemaVersion == schemaVersion &&
        other.exportedAt == exportedAt &&
        other.accountCount == accountCount &&
        other.snapshotCount == snapshotCount &&
        other.editLogCount == editLogCount &&
        other.payCycleCount == payCycleCount &&
        other.adjustmentCount == adjustmentCount &&
        other.settingCount == settingCount;
  }

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        exportedAt,
        accountCount,
        snapshotCount,
        editLogCount,
        payCycleCount,
        adjustmentCount,
        settingCount,
      );

  @override
  String toString() =>
      'BackupSummary(schemaVersion: $schemaVersion, exportedAt: $exportedAt, '
      'accounts: $accountCount, snapshots: $snapshotCount, '
      'editLogs: $editLogCount, payCycles: $payCycleCount, '
      'adjustments: $adjustmentCount, settings: $settingCount)';
}

/// Repository providing lossless JSON backup/restore across all 6 SQLite tables
/// and UTF-8 BOM daily carry-forward CSV export.
class BackupRepository {
  BackupRepository(
    this._db, {
    ValuationEngine? valuationEngine,
  }) : _valuationEngine = valuationEngine ?? const ValuationEngine();

  static const int currentSchemaVersion = 1;

  static const JsonEncoder _prettyJson = JsonEncoder.withIndent('  ');
  static final RegExp _isoTimestampPrefixPattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}T',
  );

  final AppDatabase _db;
  final ValuationEngine _valuationEngine;

  /// Exports all 6 SQLite tables into a lossless, deterministic JSON string.
  Future<String> exportJson({DateTime? exportedAt}) async {
    final timestamp = DateKey.formatUtcTimestamp(exportedAt ?? DateTime.now());

    final payload = await _db.transaction(() async {
      final accounts = await _getOrderedAccounts();
      final snapshots = await (_db.select(_db.balanceSnapshots)
            ..orderBy([
              (t) => OrderingTerm.asc(t.recordDate),
              (t) => OrderingTerm.asc(t.accountId),
            ]))
          .get();
      final editLogs = await (_db.select(_db.balanceEditLogs)
            ..orderBy([
              (t) => OrderingTerm.asc(t.editedAt),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
      final payCycles = await (_db.select(_db.payCycles)
            ..orderBy([
              (t) => OrderingTerm.asc(t.startDate),
              (t) => OrderingTerm.asc(t.cycleKey),
            ]))
          .get();
      final adjustments = await (_db.select(_db.cycleAdjustments)
            ..orderBy([
              (t) => OrderingTerm.asc(t.createdAt),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
      final settings = await (_db.select(_db.appSettings)
            ..orderBy([(t) => OrderingTerm.asc(t.key)]))
          .get();

      return <String, dynamic>{
        'schemaVersion': currentSchemaVersion,
        'exportedAt': timestamp,
        'accounts': accounts
            .map(
              (a) => <String, dynamic>{
                'id': a.id,
                'name': a.name,
                'category': a.category,
                'iconKey': a.iconKey,
                'accentColor': a.accentColor,
                'sortOrder': a.sortOrder,
                'isArchived': a.isArchived,
                'archivedAt': a.archivedAt,
                'createdAt': a.createdAt,
              },
            )
            .toList(growable: false),
        'balanceSnapshots': snapshots
            .map(
              (s) => <String, dynamic>{
                'accountId': s.accountId,
                'recordDate': s.recordDate,
                'balanceCents': s.balanceCents,
                'updatedAt': s.updatedAt,
              },
            )
            .toList(growable: false),
        'balanceEditLogs': editLogs
            .map(
              (l) => <String, dynamic>{
                'id': l.id,
                'accountId': l.accountId,
                'recordDate': l.recordDate,
                'previousCents': l.previousCents,
                'newCents': l.newCents,
                'editedAt': l.editedAt,
                'note': l.note,
              },
            )
            .toList(growable: false),
        'payCycles': payCycles
            .map(
              (c) => <String, dynamic>{
                'cycleKey': c.cycleKey,
                'startDate': c.startDate,
                'endDate': c.endDate,
                'isManualOverride': c.isManualOverride,
              },
            )
            .toList(growable: false),
        'cycleAdjustments': adjustments
            .map(
              (adj) => <String, dynamic>{
                'id': adj.id,
                'cycleKey': adj.cycleKey,
                'type': adj.type,
                'amountCents': adj.amountCents,
                'label': adj.label,
                'createdAt': adj.createdAt,
              },
            )
            .toList(growable: false),
        'appSettings': settings
            .map(
              (s) => <String, dynamic>{
                'key': s.key,
                'value': s.value,
              },
            )
            .toList(growable: false),
      };
    });

    return _prettyJson.convert(payload);
  }

  /// Validates [rawJson] completely in memory without mutating the database.
  ///
  /// Throws [BackupValidationException] on malformed JSON, unsupported
  /// `schemaVersion`, invalid enum/date/money fields, duplicate primary keys,
  /// or broken foreign-key references.
  Future<BackupSummary> validateJson(String rawJson) async {
    final parsed = _parseAndValidate(rawJson);
    return parsed.summary;
  }

  /// Validates [rawJson] in memory and replaces all 6 SQLite tables inside a
  /// single atomic transaction.
  Future<void> restoreFromJson(String rawJson) async {
    final parsed = _parseAndValidate(rawJson);

    await _db.transaction(() async {
      await _db.delete(_db.cycleAdjustments).go();
      await _db.delete(_db.balanceEditLogs).go();
      await _db.delete(_db.balanceSnapshots).go();
      await _db.delete(_db.payCycles).go();
      await _db.delete(_db.accounts).go();
      await _db.delete(_db.appSettings).go();

      await _db.batch((batch) {
        if (parsed.accounts.isNotEmpty) {
          batch.insertAll(_db.accounts, parsed.accounts);
        }
        if (parsed.balanceSnapshots.isNotEmpty) {
          batch.insertAll(_db.balanceSnapshots, parsed.balanceSnapshots);
        }
        if (parsed.balanceEditLogs.isNotEmpty) {
          batch.insertAll(_db.balanceEditLogs, parsed.balanceEditLogs);
        }
        if (parsed.payCycles.isNotEmpty) {
          batch.insertAll(_db.payCycles, parsed.payCycles);
        }
        if (parsed.cycleAdjustments.isNotEmpty) {
          batch.insertAll(_db.cycleAdjustments, parsed.cycleAdjustments);
        }
        if (parsed.appSettings.isNotEmpty) {
          batch.insertAll(_db.appSettings, parsed.appSettings);
        }
      });
    });
  }

  /// Exports a UTF-8 BOM CSV containing one carry-forward row per calendar day
  /// from the earliest snapshot date up to [todayKey].
  Future<String> exportDailyCsv({required String todayKey}) async {
    final todayDt = DateKey.parse(todayKey);

    final (accounts, snapshots) = await _db.transaction(() async {
      final loadedAccounts = await _getOrderedAccounts();
      final loadedSnapshots = await (_db.select(_db.balanceSnapshots)
            ..orderBy([
              (t) => OrderingTerm.asc(t.recordDate),
              (t) => OrderingTerm.asc(t.accountId),
            ]))
          .get();
      return (loadedAccounts, loadedSnapshots);
    });

    final header = <String>[
      '日期',
      '总资产',
      '流动资金',
      '投资理财',
      '总负债',
      '净资产',
      for (final account in accounts) _escapeCsvTextCell(account.name),
    ];

    final index = _valuationEngine.buildIndex(snapshots);
    final earliest = index.earliestDate;
    if (earliest == null || earliest.compareTo(todayKey) > 0) {
      return '\uFEFF${header.join(',')}';
    }

    final earliestDt = DateKey.parse(earliest);
    final totalDays = DateKey.daysBetween(earliest, todayKey);
    assert(!earliestDt.isAfter(todayDt));

    final lines = <String>[header.join(',')];
    for (var dayOffset = 0; dayOffset <= totalDays; dayOffset++) {
      final dateKey = DateKey.format(
        DateTime(earliestDt.year, earliestDt.month, earliestDt.day + dayOffset),
      );
      final valuation = index.evaluateOn(dateKey, accounts);

      final row = <String>[
        dateKey,
        _formatCsvYuan(valuation.totalAssetCents),
        _formatCsvYuan(valuation.totalLiquidCents),
        _formatCsvYuan(valuation.totalInvestmentCents),
        _formatCsvYuan(valuation.totalLiabilityCents),
        _formatCsvYuan(valuation.netWorthCents),
        for (final account in accounts)
          _formatCsvYuan(index.effectiveBalanceOn(account.id, dateKey)),
      ];
      lines.add(row.join(','));
    }

    return '\uFEFF${lines.join('\n')}';
  }

  Future<List<AccountRow>> _getOrderedAccounts() {
    return (_db.select(_db.accounts)
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  static _ValidatedBackupPayload _parseAndValidate(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (e) {
      throw BackupValidationException('Malformed JSON: ${e.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'Backup root must be a JSON object',
      );
    }

    final rawSchemaVersion = decoded['schemaVersion'];
    if (rawSchemaVersion is! int) {
      throw BackupValidationException(
        'Invalid schemaVersion: expected integer, got $rawSchemaVersion',
      );
    }
    if (rawSchemaVersion != currentSchemaVersion) {
      throw BackupValidationException(
        'Unsupported schemaVersion: $rawSchemaVersion '
        '(expected $currentSchemaVersion)',
      );
    }

    final exportedAt = _requireTimestamp(decoded, 'exportedAt', 'root');

    final parsedAccounts = _parseAccounts(
      _requireObjectList(decoded, 'accounts'),
    );
    final balanceSnapshots = _parseSnapshots(
      _requireObjectList(decoded, 'balanceSnapshots'),
      parsedAccounts.ids,
    );
    final balanceEditLogs = _parseEditLogs(
      _requireObjectList(decoded, 'balanceEditLogs'),
      parsedAccounts.ids,
    );
    final parsedPayCycles = _parsePayCycles(
      _requireObjectList(decoded, 'payCycles'),
    );
    final cycleAdjustments = _parseAdjustments(
      _requireObjectList(decoded, 'cycleAdjustments'),
      parsedPayCycles.keys,
    );
    final appSettings = _parseSettings(
      _requireObjectList(decoded, 'appSettings'),
    );

    final summary = BackupSummary(
      schemaVersion: rawSchemaVersion,
      exportedAt: exportedAt,
      accountCount: parsedAccounts.rows.length,
      snapshotCount: balanceSnapshots.length,
      editLogCount: balanceEditLogs.length,
      payCycleCount: parsedPayCycles.rows.length,
      adjustmentCount: cycleAdjustments.length,
      settingCount: appSettings.length,
    );

    return _ValidatedBackupPayload(
      summary: summary,
      accounts: parsedAccounts.rows,
      balanceSnapshots: balanceSnapshots,
      balanceEditLogs: balanceEditLogs,
      payCycles: parsedPayCycles.rows,
      cycleAdjustments: cycleAdjustments,
      appSettings: appSettings,
    );
  }

  static ({List<AccountRow> rows, Set<String> ids}) _parseAccounts(
    List<Map<String, dynamic>> rawAccounts,
  ) {
    final accountIds = <String>{};
    final accounts = <AccountRow>[];
    for (var i = 0; i < rawAccounts.length; i++) {
      final item = rawAccounts[i];
      final ctx = 'accounts[$i]';
      final id = _requireNonEmptyString(item, 'id', ctx);
      if (!accountIds.add(id)) {
        throw BackupValidationException('Duplicate account id "$id" at $ctx');
      }

      final name = _requireNonEmptyString(item, 'name', ctx).trim();
      if (name.isEmpty) {
        throw BackupValidationException('Account name cannot be blank at $ctx');
      }

      final rawCategory = _requireNonEmptyString(item, 'category', ctx);
      try {
        AssetCategory.fromStorage(rawCategory);
      } on ArgumentError {
        throw BackupValidationException(
          'Invalid asset category "$rawCategory" at $ctx',
        );
      }

      final iconKey = _requireNonEmptyString(item, 'iconKey', ctx);
      final accentColor = _requireInt(item, 'accentColor', ctx);
      final sortOrder = _requireInt(item, 'sortOrder', ctx);
      final isArchived = _requireBool(item, 'isArchived', ctx);
      final archivedAt = _optionalDateOrTimestamp(item, 'archivedAt', ctx);
      final createdAt = _requireTimestamp(item, 'createdAt', ctx);

      accounts.add(
        AccountRow(
          id: id,
          name: name,
          category: rawCategory,
          iconKey: iconKey,
          accentColor: accentColor,
          sortOrder: sortOrder,
          isArchived: isArchived,
          archivedAt: archivedAt,
          createdAt: createdAt,
        ),
      );
    }
    return (rows: accounts, ids: accountIds);
  }

  static List<BalanceSnapshotRow> _parseSnapshots(
    List<Map<String, dynamic>> rawSnapshots,
    Set<String> accountIds,
  ) {
    final snapshotKeys = <String>{};
    final balanceSnapshots = <BalanceSnapshotRow>[];
    for (var i = 0; i < rawSnapshots.length; i++) {
      final item = rawSnapshots[i];
      final ctx = 'balanceSnapshots[$i]';
      final accountId = _requireNonEmptyString(item, 'accountId', ctx);
      if (!accountIds.contains(accountId)) {
        throw BackupValidationException(
          'Orphan snapshot accountId "$accountId" at $ctx',
        );
      }
      final recordDate = _requireDateKey(item, 'recordDate', ctx);
      final pk = '$accountId\x00$recordDate';
      if (!snapshotKeys.add(pk)) {
        throw BackupValidationException(
          'Duplicate snapshot ($accountId, $recordDate) at $ctx',
        );
      }

      final balanceCents = _requireInt(
        item,
        'balanceCents',
        ctx,
        nonNegative: true,
      );
      final updatedAt = _requireTimestamp(item, 'updatedAt', ctx);

      balanceSnapshots.add(
        BalanceSnapshotRow(
          accountId: accountId,
          recordDate: recordDate,
          balanceCents: balanceCents,
          updatedAt: updatedAt,
        ),
      );
    }
    return balanceSnapshots;
  }

  static List<BalanceEditLogRow> _parseEditLogs(
    List<Map<String, dynamic>> rawEditLogs,
    Set<String> accountIds,
  ) {
    final editLogIds = <String>{};
    final balanceEditLogs = <BalanceEditLogRow>[];
    for (var i = 0; i < rawEditLogs.length; i++) {
      final item = rawEditLogs[i];
      final ctx = 'balanceEditLogs[$i]';
      final id = _requireNonEmptyString(item, 'id', ctx);
      if (!editLogIds.add(id)) {
        throw BackupValidationException('Duplicate edit log id "$id" at $ctx');
      }
      final accountId = _requireNonEmptyString(item, 'accountId', ctx);
      if (!accountIds.contains(accountId)) {
        throw BackupValidationException(
          'Orphan edit log accountId "$accountId" at $ctx',
        );
      }

      final recordDate = _requireDateKey(item, 'recordDate', ctx);
      final previousCents = _requireInt(
        item,
        'previousCents',
        ctx,
        nonNegative: true,
      );
      final newCents = _requireInt(item, 'newCents', ctx, nonNegative: true);
      final editedAt = _requireTimestamp(item, 'editedAt', ctx);
      final note = _optionalString(item, 'note', ctx);

      balanceEditLogs.add(
        BalanceEditLogRow(
          id: id,
          accountId: accountId,
          recordDate: recordDate,
          previousCents: previousCents,
          newCents: newCents,
          editedAt: editedAt,
          note: note,
        ),
      );
    }
    return balanceEditLogs;
  }

  static ({List<PayCycleRow> rows, Set<String> keys}) _parsePayCycles(
    List<Map<String, dynamic>> rawPayCycles,
  ) {
    final cycleKeys = <String>{};
    final payCycles = <PayCycleRow>[];
    for (var i = 0; i < rawPayCycles.length; i++) {
      final item = rawPayCycles[i];
      final ctx = 'payCycles[$i]';
      final cycleKey = _requireNonEmptyString(item, 'cycleKey', ctx);
      if (!cycleKeys.add(cycleKey)) {
        throw BackupValidationException(
          'Duplicate pay cycle key "$cycleKey" at $ctx',
        );
      }

      final startDate = _requireDateKey(item, 'startDate', ctx);
      final endDate = _requireDateKey(item, 'endDate', ctx);
      if (DateKey.isAfter(startDate, endDate)) {
        throw BackupValidationException(
          'Pay cycle startDate "$startDate" is after endDate "$endDate" at $ctx',
        );
      }
      final isManualOverride = _requireBool(item, 'isManualOverride', ctx);

      payCycles.add(
        PayCycleRow(
          cycleKey: cycleKey,
          startDate: startDate,
          endDate: endDate,
          isManualOverride: isManualOverride,
        ),
      );
    }
    return (rows: payCycles, keys: cycleKeys);
  }

  static List<CycleAdjustmentRow> _parseAdjustments(
    List<Map<String, dynamic>> rawAdjustments,
    Set<String> cycleKeys,
  ) {
    final adjustmentIds = <String>{};
    final cycleAdjustments = <CycleAdjustmentRow>[];
    for (var i = 0; i < rawAdjustments.length; i++) {
      final item = rawAdjustments[i];
      final ctx = 'cycleAdjustments[$i]';
      final id = _requireNonEmptyString(item, 'id', ctx);
      if (!adjustmentIds.add(id)) {
        throw BackupValidationException(
          'Duplicate adjustment id "$id" at $ctx',
        );
      }
      final cycleKey = _requireNonEmptyString(item, 'cycleKey', ctx);
      if (!cycleKeys.contains(cycleKey)) {
        throw BackupValidationException(
          'Orphan cycle adjustment cycleKey "$cycleKey" at $ctx',
        );
      }

      final rawType = _requireNonEmptyString(item, 'type', ctx);
      try {
        AdjustmentType.fromStorage(rawType);
      } on ArgumentError {
        throw BackupValidationException(
          'Invalid adjustment type "$rawType" at $ctx',
        );
      }

      final amountCents = _requireInt(
        item,
        'amountCents',
        ctx,
        nonNegative: true,
      );
      final label = _optionalString(item, 'label', ctx);
      final createdAt = _requireTimestamp(item, 'createdAt', ctx);

      cycleAdjustments.add(
        CycleAdjustmentRow(
          id: id,
          cycleKey: cycleKey,
          type: rawType,
          amountCents: amountCents,
          label: label,
          createdAt: createdAt,
        ),
      );
    }
    return cycleAdjustments;
  }

  static const Set<String> _validThemeModes = {'system', 'light', 'dark'};
  static const Set<String> _validGainLossSchemes = {
    'green_up_red_down',
    'red_up_green_down',
  };
  static const Set<String> _booleanSettingKeys = {
    'hide_amounts_on_launch',
    'biometric_lock_enabled',
    'payday_enabled',
    'payday_is_last_day',
    'payday_shift_weekend_to_friday',
    'payday_shift_weekend',
  };
  static final RegExp _unsignedDigitsPattern = RegExp(r'^\d+$');

  static List<AppSettingRow> _parseSettings(
    List<Map<String, dynamic>> rawSettings,
  ) {
    final settingKeys = <String>{};
    final settingsMap = <String, String>{};
    final appSettings = <AppSettingRow>[];
    for (var i = 0; i < rawSettings.length; i++) {
      final item = rawSettings[i];
      final ctx = 'appSettings[$i]';
      final key = _requireNonEmptyString(item, 'key', ctx);
      if (!settingKeys.add(key)) {
        throw BackupValidationException(
          'Duplicate appSetting key "$key" at $ctx',
        );
      }
      final value = _requireString(item, 'value', ctx);
      _validateSettingValue(key: key, value: value, ctx: ctx);

      settingsMap[key] = value;
      appSettings.add(AppSettingRow(key: key, value: value));
    }

    if (settingsMap['payday_enabled'] == 'true' &&
        settingsMap['payday_is_last_day'] != 'true' &&
        !settingsMap.containsKey('payday_day')) {
      throw const BackupValidationException(
        'appSettings requires "payday_day" (1..28) when "payday_enabled" is "true" '
        'and "payday_is_last_day" is not "true"',
      );
    }

    return appSettings;
  }

  static void _validateSettingValue({
    required String key,
    required String value,
    required String ctx,
  }) {
    if (key == 'theme_mode') {
      if (!_validThemeModes.contains(value)) {
        throw BackupValidationException(
          'Invalid appSetting "theme_mode" value "$value" at $ctx',
        );
      }
      return;
    }

    if (key == 'gain_loss_scheme') {
      if (!_validGainLossSchemes.contains(value)) {
        throw BackupValidationException(
          'Invalid appSetting "gain_loss_scheme" value "$value" at $ctx',
        );
      }
      return;
    }

    if (_booleanSettingKeys.contains(key)) {
      if (value != 'true' && value != 'false') {
        throw BackupValidationException(
          'Invalid boolean appSetting "$key" value "$value" at $ctx',
        );
      }
      return;
    }

    if (key == 'payday_day') {
      final parsed = _unsignedDigitsPattern.hasMatch(value)
          ? int.tryParse(value)
          : null;
      if (parsed == null || parsed < 1 || parsed > 28) {
        throw BackupValidationException(
          'Invalid appSetting "payday_day" value "$value" at $ctx (expected 1..28)',
        );
      }
      return;
    }

    if (key == 'payday_default_salary_cents') {
      final parsed = _unsignedDigitsPattern.hasMatch(value)
          ? int.tryParse(value)
          : null;
      if (parsed == null || parsed < 0) {
        throw BackupValidationException(
          'Invalid appSetting "payday_default_salary_cents" value "$value" at $ctx',
        );
      }
    }
  }

  static List<Map<String, dynamic>> _requireObjectList(
    Map<String, dynamic> root,
    String key,
  ) {
    if (!root.containsKey(key)) {
      throw BackupValidationException('Missing required section "$key"');
    }
    final rawList = root[key];
    if (rawList is! List<dynamic>) {
      throw BackupValidationException(
        'Section "$key" must be a JSON array',
      );
    }

    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < rawList.length; i++) {
      final element = rawList[i];
      if (element is! Map<String, dynamic>) {
        throw BackupValidationException(
          'Element $key[$i] must be a JSON object',
        );
      }
      result.add(element);
    }
    return result;
  }

  static String _requireNonEmptyString(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    final value = _requireString(map, key, ctx);
    if (value.isEmpty) {
      throw BackupValidationException('Field $ctx.$key must be non-empty');
    }
    return value;
  }

  static String _requireString(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    if (!map.containsKey(key) || map[key] is! String) {
      throw BackupValidationException('Field $ctx.$key must be a string');
    }
    return map[key] as String;
  }

  static String? _optionalString(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    final value = map[key];
    if (value == null) return null;
    if (value is! String) {
      throw BackupValidationException(
        'Field $ctx.$key must be a string or null',
      );
    }
    return value;
  }

  static int _requireInt(
    Map<String, dynamic> map,
    String key,
    String ctx, {
    bool nonNegative = false,
  }) {
    if (!map.containsKey(key) || map[key] is! int) {
      throw BackupValidationException('Field $ctx.$key must be an integer');
    }
    final value = map[key] as int;
    if (nonNegative && value < 0) {
      throw BackupValidationException(
        'Field $ctx.$key must be non-negative (got $value)',
      );
    }
    return value;
  }

  static bool _requireBool(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    if (!map.containsKey(key) || map[key] is! bool) {
      throw BackupValidationException('Field $ctx.$key must be a boolean');
    }
    return map[key] as bool;
  }

  static String _requireDateKey(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    final value = _requireNonEmptyString(map, key, ctx);
    try {
      DateKey.parse(value);
    } on FormatException catch (e) {
      throw BackupValidationException(
        'Invalid date at $ctx.$key: ${e.message}',
      );
    }
    return value;
  }

  static String _requireTimestamp(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    final value = _requireNonEmptyString(map, key, ctx);
    _validateTimestampString(value, '$ctx.$key');
    return value;
  }

  static String? _optionalDateOrTimestamp(
    Map<String, dynamic> map,
    String key,
    String ctx,
  ) {
    final value = _optionalString(map, key, ctx);
    if (value == null) return null;
    if (value.isEmpty) {
      throw BackupValidationException(
        'Field $ctx.$key must be null or a non-empty date/timestamp',
      );
    }
    if (value.length == 10 && !value.contains('T')) {
      try {
        DateKey.parse(value);
      } on FormatException catch (e) {
        throw BackupValidationException(
          'Invalid date at $ctx.$key: ${e.message}',
        );
      }
      return value;
    }
    _validateTimestampString(value, '$ctx.$key');
    return value;
  }

  static void _validateTimestampString(String value, String fieldPath) {
    if (value != value.trim() || !_isoTimestampPrefixPattern.hasMatch(value)) {
      throw BackupValidationException(
        'Invalid ISO-8601 timestamp at $fieldPath: "$value"',
      );
    }
    try {
      DateKey.parse(value.substring(0, 10));
    } on FormatException catch (e) {
      throw BackupValidationException(
        'Invalid calendar date at $fieldPath: ${e.message}',
      );
    }
    if (DateTime.tryParse(value) == null) {
      throw BackupValidationException(
        'Invalid timestamp at $fieldPath: "$value"',
      );
    }
  }

  static String _formatCsvYuan(int cents) {
    final isNegative = cents < 0;
    final absCents = cents.abs();
    final yuan = absCents ~/ 100;
    final fen = absCents.remainder(100);
    final sign = isNegative ? '-' : '';
    return '$sign$yuan.${fen.toString().padLeft(2, '0')}';
  }

  static String _escapeCsvTextCell(String value) {
    var safe = value;
    if (safe.isNotEmpty) {
      final first = safe[0];
      if (first == '=' ||
          first == '+' ||
          first == '-' ||
          first == '@' ||
          first == '\t' ||
          first == '\r') {
        safe = "'$safe";
      }
    }
    if (safe.contains('"') ||
        safe.contains(',') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }
}

final class _ValidatedBackupPayload {
  const _ValidatedBackupPayload({
    required this.summary,
    required this.accounts,
    required this.balanceSnapshots,
    required this.balanceEditLogs,
    required this.payCycles,
    required this.cycleAdjustments,
    required this.appSettings,
  });

  final BackupSummary summary;
  final List<AccountRow> accounts;
  final List<BalanceSnapshotRow> balanceSnapshots;
  final List<BalanceEditLogRow> balanceEditLogs;
  final List<PayCycleRow> payCycles;
  final List<CycleAdjustmentRow> cycleAdjustments;
  final List<AppSettingRow> appSettings;
}
