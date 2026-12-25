import 'dart:typed_data';

import 'package:clear_asset/core/utils/csv_table_reader.dart';
import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:clear_asset/core/utils/xlsx_table_reader.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/domain/models/asset_category.dart';

/// Supported external / internal spreadsheet formats for import.
enum ImportSourceFormat {
  clearAssetDailyCsv,
  genericSnapshotLong,
  genericSnapshotWide,
  bankStatementWithBalance,
  wechatBill,
  alipayBill,
  qianjiBill;

  bool get isModeB =>
      this == wechatBill || this == alipayBill || this == qianjiBill;

  String get shortNote => switch (this) {
        clearAssetDailyCsv => '净界表格',
        genericSnapshotLong => '余额表',
        genericSnapshotWide => '余额表',
        bankStatementWithBalance => '银行对账单',
        wechatBill => '微信账单',
        alipayBill => '支付宝账单',
        qianjiBill => '钱迹账单',
      };

  String get displayName => switch (this) {
        clearAssetDailyCsv => '净界每日资产表',
        genericSnapshotLong => '自定义余额长表',
        genericSnapshotWide => '自定义余额宽表',
        bankStatementWithBalance => '银行卡对账单',
        wechatBill => '微信支付账单',
        alipayBill => '支付宝账单',
        qianjiBill => '钱迹账单',
      };
}

/// Exception thrown when a `.csv` or `.xlsx` file cannot be matched or parsed.
final class TabularImportException implements Exception {
  const TabularImportException(this.message);

  final String message;

  @override
  String toString() => 'TabularImportException: $message';
}

/// One end-of-day snapshot produced for a single calendar day.
class ImportedDaySnapshot {
  const ImportedDaySnapshot({
    required this.dateKey,
    required this.balanceCents,
    this.previousBalanceCents,
  });

  final String dateKey;
  final int balanceCents;
  final int? previousBalanceCents;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImportedDaySnapshot &&
          other.dateKey == dateKey &&
          other.balanceCents == balanceCents &&
          other.previousBalanceCents == previousBalanceCents;

  @override
  int get hashCode =>
      Object.hash(dateKey, balanceCents, previousBalanceCents);
}

/// Daily aggregated cash-flow record for Mode B back-calculation.
class ModeBDailyDelta {
  const ModeBDailyDelta({
    required this.dateKey,
    required this.cashFlowDeltaCents,
    required this.transactionCount,
  });

  final String dateKey;

  /// Net cash flow in integer cents (`+` = inflow, `-` = outflow).
  final int cashFlowDeltaCents;
  final int transactionCount;
}

/// Discovered account inside an imported file before mapping to SQLite.
class ParsedImportAccount {
  const ParsedImportAccount({
    required this.sourceName,
    required this.suggestedCategory,
    required this.suggestedIconKey,
    required this.suggestedAccentColor,
    required this.rawRowCount,
    required this.homogeneousSnapshots,
    required this.modeBDailyDeltas,
    this.isUnassignedAccount = false,
  });

  final String sourceName;
  final AssetCategory suggestedCategory;
  final String suggestedIconKey;
  final int suggestedAccentColor;
  final int rawRowCount;

  /// Non-empty for homogeneous snapshot files (one entry per calendar day).
  final List<ImportedDaySnapshot> homogeneousSnapshots;

  /// Non-empty for Mode B bill files (one entry per calendar day).
  final List<ModeBDailyDelta> modeBDailyDeltas;

  final bool isUnassignedAccount;

  bool get isModeB => modeBDailyDeltas.isNotEmpty;

  int get mergedDayCount => homogeneousSnapshots.isNotEmpty
      ? homogeneousSnapshots.length
      : modeBDailyDeltas.length;

  String? get earliestDateKey {
    if (homogeneousSnapshots.isNotEmpty) {
      return homogeneousSnapshots.first.dateKey;
    }
    if (modeBDailyDeltas.isNotEmpty) {
      return modeBDailyDeltas.first.dateKey;
    }
    return null;
  }

  String? get latestDateKey {
    if (homogeneousSnapshots.isNotEmpty) {
      return homogeneousSnapshots.last.dateKey;
    }
    if (modeBDailyDeltas.isNotEmpty) {
      return modeBDailyDeltas.last.dateKey;
    }
    return null;
  }
}

/// Complete parsed import file ready for preview and user confirmation.
class ParsedImportFile {
  const ParsedImportFile({
    required this.format,
    required this.encoding,
    required this.rawRecordCount,
    required this.skippedNeutralCount,
    required this.accounts,
  });

  final ImportSourceFormat format;
  final String encoding;
  final int rawRecordCount;
  final int skippedNeutralCount;
  final List<ParsedImportAccount> accounts;

  bool get isModeB => accounts.any((a) => a.isModeB);

  int get totalMergedDayCount =>
      accounts.fold(0, (sum, a) => sum + a.mergedDayCount);
}

/// Result of running Mode B integer-cent anchor back-calculation.
class ModeBPreviewResult {
  const ModeBPreviewResult({
    required this.snapshots,
    required this.clampedNegativeDaysCount,
  });

  final List<ImportedDaySnapshot> snapshots;
  final int clampedNegativeDaysCount;

  int? get earliestBalanceCents =>
      snapshots.isEmpty ? null : snapshots.first.balanceCents;

  int? get latestBalanceCents =>
      snapshots.isEmpty ? null : snapshots.last.balanceCents;
}

/// Parses homogeneous snapshot tables and heterogeneous Mode B bills
/// (WeChat / Alipay / Qianji) with strict calendar-day separation and pure
/// integer-cent math.
class TabularImportService {
  const TabularImportService();

  static final RegExp _dateTimePattern = RegExp(
    r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s]+(\d{1,2}):(\d{2})(?::(\d{2}))?)?',
  );
  static final RegExp _compactDatePattern = RegExp(r'^(\d{4})(\d{2})(\d{2})$');
  static final RegExp _qianjiPingzhangPattern = RegExp(
    r'平账\s*[（(]\s*([+-]?[\d,]+(?:\.\d{1,2})?)\s*(?:~|～|->|→|至|-)\s*([+-]?[\d,]+(?:\.\d{1,2})?)\s*[）)]',
  );

  /// Parses `.csv` (UTF-8 / BOM / GBK) or `.xlsx` bytes into a structured preview.
  ParsedImportFile parseFile({
    required String fileName,
    required Uint8List bytes,
    required String todayKey,
  }) {
    if (bytes.isEmpty) {
      throw const TabularImportException('所选文件为空');
    }

    final lowerName = fileName.toLowerCase();
    final bool isXlsx =
        lowerName.endsWith('.xlsx') || XlsxTableReader.isZipBytes(bytes);

    final List<List<String>> rows;
    final String encoding;
    if (isXlsx) {
      try {
        rows = XlsxTableReader.readRows(bytes);
      } on XlsxFormatException catch (e) {
        throw TabularImportException(e.message);
      }
      encoding = 'XLSX';
    } else {
      if (lowerName.endsWith('.xls')) {
        throw const TabularImportException(
          '暂不支持旧版二进制 .xls 格式，请先另存为 .xlsx 或 .csv 后导入',
        );
      }
      final ({List<List<String>> rows, String encoding}) result;
      try {
        result = CsvTableReader.readBytes(bytes);
      } on FormatException catch (e) {
        throw TabularImportException(e.message);
      }
      rows = result.rows;
      encoding = result.encoding;
    }

    if (rows.isEmpty) {
      throw const TabularImportException('表格中没有检测到可导入的数据行');
    }

    final detected = _detectHeader(rows);
    if (detected == null) {
      throw const TabularImportException(
        '无法识别当前表格格式。请确认表头包含日期/时间与余额或收支列，或在“外部软件适配说明”查看支持格式。',
      );
    }

    return switch (detected.format) {
      ImportSourceFormat.clearAssetDailyCsv => _parseClearAssetDailyCsv(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
        ),
      ImportSourceFormat.wechatBill => _parseWechatBill(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
        ),
      ImportSourceFormat.alipayBill => _parseAlipayBill(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
        ),
      ImportSourceFormat.qianjiBill => _parseQianjiBill(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
        ),
      ImportSourceFormat.bankStatementWithBalance => _parseBankStatement(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
          fileName: fileName,
        ),
      ImportSourceFormat.genericSnapshotLong => _parseGenericLong(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
        ),
      ImportSourceFormat.genericSnapshotWide => _parseGenericWide(
          rows: rows,
          headerRowIndex: detected.headerRowIndex,
          encoding: encoding,
        ),
    };
  }

  /// Back-calculates / projects daily end-of-day snapshots from [anchorDateKey]
  /// and [anchorBalanceCents] over pre-aggregated calendar-day deltas.
  ///
  /// Strictly enforces integer-cent arithmetic and clamps any sub-zero
  /// historical estimate to `0` while reporting [clampedNegativeDaysCount].
  ModeBPreviewResult buildSnapshotsForModeB({
    required ParsedImportAccount account,
    required String anchorDateKey,
    required int anchorBalanceCents,
    required bool isLiability,
  }) {
    DateKey.parse(anchorDateKey);
    if (anchorBalanceCents < 0) {
      throw ArgumentError.value(
        anchorBalanceCents,
        'anchorBalanceCents',
        'Must be non-negative',
      );
    }

    final deltasByDate = <String, int>{
      for (final d in account.modeBDailyDeltas)
        d.dateKey: isLiability ? -d.cashFlowDeltaCents : d.cashFlowDeltaCents,
    };

    if (deltasByDate.isEmpty) {
      return ModeBPreviewResult(
        snapshots: [
          ImportedDaySnapshot(
            dateKey: anchorDateKey,
            balanceCents: anchorBalanceCents,
          ),
        ],
        clampedNegativeDaysCount: 0,
      );
    }

    final sortedDates = deltasByDate.keys.toList()..sort();
    final rawByDate = <String, int>{};

    // Anchor end-of-day snapshot on anchorDateKey.
    rawByDate[anchorDateKey] = anchorBalanceCents;

    // Walk backward across active dates <= anchorDateKey.
    var running = anchorBalanceCents;
    for (var i = sortedDates.length - 1; i >= 0; i--) {
      final date = sortedDates[i];
      if (date.compareTo(anchorDateKey) > 0) continue;

      // Snapshot at end of `date` is current `running`.
      rawByDate[date] = running;

      // Balance at end of day immediately before `date`:
      final dayDelta = deltasByDate[date]!;
      running = running - dayDelta;
      final prevDate = DateKey.addDays(date, -1);
      // Only fill prevDate with opening balance if another date hasn't already
      // superseded it in later backward steps.
      rawByDate.putIfAbsent(prevDate, () => running);
    }

    // Walk forward across active dates > anchorDateKey.
    running = anchorBalanceCents;
    for (final date in sortedDates) {
      if (date.compareTo(anchorDateKey) <= 0) continue;
      running = running + deltasByDate[date]!;
      rawByDate[date] = running;
    }

    final allDates = rawByDate.keys.toList()..sort();
    var clampedCount = 0;
    final normalized = <ImportedDaySnapshot>[];
    for (final date in allDates) {
      var val = rawByDate[date]!;
      if (val < 0) {
        val = 0;
        clampedCount++;
      }
      normalized.add(ImportedDaySnapshot(dateKey: date, balanceCents: val));
    }

    final compacted = _compactConstantSnapshots(
      normalized,
      alwaysKeepDates: {anchorDateKey},
    );
    return ModeBPreviewResult(
      snapshots: compacted,
      clampedNegativeDaysCount: clampedCount,
    );
  }

  _DetectedHeader? _detectHeader(List<List<String>> rows) {
    final scanLimit = rows.length < 40 ? rows.length : 40;
    for (var r = 0; r < scanLimit; r++) {
      final headers = rows[r].map(_cleanHeaderCell).toList(growable: false);
      if (headers.where((h) => h.isNotEmpty).length < 2) continue;

      if (_hasAllHeaders(headers, ['日期', '总资产', '流动资金', '投资理财', '总负债', '净资产'])) {
        return _DetectedHeader(ImportSourceFormat.clearAssetDailyCsv, r);
      }

      if (_hasAllHeaders(headers, ['交易时间', '收/支', '支付方式']) &&
          _findHeaderIndex(headers, ['金额(元)', '金额（元）', '金额']) != null) {
        return _DetectedHeader(ImportSourceFormat.wechatBill, r);
      }

      if (_findHeaderIndex(headers, ['交易时间', '交易创建时间', '付款时间']) != null &&
          _hasHeader(headers, '收/支') &&
          _findHeaderIndex(headers, ['金额', '金额(元)', '金额（元）']) != null &&
          _findHeaderIndex(headers, ['收/付款方式', '资金状态', '交易状态']) != null) {
        return _DetectedHeader(ImportSourceFormat.alipayBill, r);
      }

      if (_hasAllHeaders(headers, ['时间', '类型', '金额', '账户1'])) {
        return _DetectedHeader(ImportSourceFormat.qianjiBill, r);
      }

      final hasDateCol = _findHeaderIndex(headers, [
            '日期',
            '记账日期',
            '交易日期',
            '交易时间',
            '时间',
            'Date',
          ]) !=
          null;
      final hasAccountCol = _findHeaderIndex(headers, [
            '账户',
            '账户名',
            '账户名称',
            '平台',
            'Account',
          ]) !=
          null;
      final hasExplicitBalanceCol = _findHeaderIndex(headers, [
            '联机余额',
            '账户余额',
            '本次余额',
            '当前余额',
            '余额',
            '余额(元)',
            '余额（元）',
            'Balance',
          ]) !=
          null;

      if (hasDateCol && hasAccountCol && hasExplicitBalanceCol) {
        return _DetectedHeader(ImportSourceFormat.genericSnapshotLong, r);
      }

      if (hasDateCol && !hasAccountCol && hasExplicitBalanceCol) {
        return _DetectedHeader(ImportSourceFormat.bankStatementWithBalance, r);
      }

      if (hasDateCol &&
          _findHeaderIndex(headers, ['余额', '金额', '金额(元)']) != null &&
          hasAccountCol) {
        return _DetectedHeader(ImportSourceFormat.genericSnapshotLong, r);
      }

      if (_findHeaderIndex(headers, ['日期', 'Date']) == 0 &&
          headers.length >= 2 &&
          r + 1 < rows.length &&
          _looksLikeWideSnapshotRow(rows[r + 1])) {
        return _DetectedHeader(ImportSourceFormat.genericSnapshotWide, r);
      }
    }
    return null;
  }

  bool _looksLikeWideSnapshotRow(List<String> row) {
    if (row.length < 2) return false;
    if (_parseDateTimeParts(row[0]) == null) return false;
    return row.skip(1).any((cell) => _tryParseYuanToCents(cell) != null);
  }

  ParsedImportFile _parseClearAssetDailyCsv({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final netWorthIndex = headers.indexOf('净资产');
    if (netWorthIndex < 0 || netWorthIndex + 1 >= headers.length) {
      throw const TabularImportException('净界 CSV 缺少账户明细列');
    }

    final accountNames = headers.sublist(netWorthIndex + 1);
    final rawSnapshots = <String, List<_TimedSnapshot>>{
      for (final name in accountNames)
        if (name.trim().isNotEmpty) name.trim(): <_TimedSnapshot>[],
    };

    var rawRows = 0;
    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;
      final dateParts = _parseDateTimeParts(row[0]);
      if (dateParts == null) continue;
      rawRows++;

      for (var c = netWorthIndex + 1; c < headers.length; c++) {
        final accountName = headers[c].trim();
        if (accountName.isEmpty) continue;
        final rawCell = c < row.length ? row[c] : '';
        final cents = _tryParseYuanToCents(rawCell);
        if (cents == null || cents < 0) continue;
        rawSnapshots[accountName]!.add(
          _TimedSnapshot(
            dateKey: dateParts.dateKey,
            sortStamp: dateParts.sortStamp,
            rowIndex: r,
            balanceCents: cents,
          ),
        );
      }
    }

    final accounts = <ParsedImportAccount>[];
    for (final entry in rawSnapshots.entries) {
      final collapsed = _collapseHomogeneousSameDay(entry.value);
      if (collapsed.isEmpty) continue;
      // Drop leading zero placeholders when the account only begins later.
      final firstNonZeroIdx = collapsed.indexWhere((s) => s.balanceCents > 0);
      final trimmed = firstNonZeroIdx > 0
          ? collapsed.sublist(firstNonZeroIdx)
          : collapsed;
      final compacted = _compactConstantSnapshots(trimmed);
      final inferred = AccountIconRegistry.inferPresetForName(entry.key);
      accounts.add(
        ParsedImportAccount(
          sourceName: entry.key,
          suggestedCategory: inferred.defaultCategory,
          suggestedIconKey: inferred.iconKey,
          suggestedAccentColor: inferred.defaultAccentColor,
          rawRowCount: entry.value.length,
          homogeneousSnapshots: compacted,
          modeBDailyDeltas: const <ModeBDailyDelta>[],
        ),
      );
    }

    if (accounts.isEmpty) {
      throw const TabularImportException('净界 CSV 中未找到有效账户余额记录');
    }

    return ParsedImportFile(
      format: ImportSourceFormat.clearAssetDailyCsv,
      encoding: encoding,
      rawRecordCount: rawRows,
      skippedNeutralCount: 0,
      accounts: accounts,
    );
  }

  ParsedImportFile _parseGenericWide({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final dateIdx = _findHeaderIndex(headers, ['日期', 'Date']) ?? 0;

    final rawSnapshots = <String, List<_TimedSnapshot>>{};
    for (var c = 0; c < headers.length; c++) {
      if (c == dateIdx) continue;
      final name = headers[c].trim();
      if (name.isEmpty) continue;
      rawSnapshots.putIfAbsent(name, () => <_TimedSnapshot>[]);
    }

    var rawRows = 0;
    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (dateIdx >= row.length) continue;
      final dateParts = _parseDateTimeParts(row[dateIdx]);
      if (dateParts == null) continue;
      rawRows++;

      for (var c = 0; c < headers.length; c++) {
        if (c == dateIdx) continue;
        final name = headers[c].trim();
        if (name.isEmpty || c >= row.length) continue;
        final cents = _tryParseYuanToCents(row[c]);
        if (cents == null || cents < 0) continue;
        rawSnapshots[name]?.add(
          _TimedSnapshot(
            dateKey: dateParts.dateKey,
            sortStamp: dateParts.sortStamp,
            rowIndex: r,
            balanceCents: cents,
          ),
        );
      }
    }

    return _buildHomogeneousResult(
      format: ImportSourceFormat.genericSnapshotWide,
      encoding: encoding,
      rawRecordCount: rawRows,
      rawSnapshots: rawSnapshots,
    );
  }

  ParsedImportFile _parseGenericLong({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final dateIdx = _findHeaderIndex(headers, [
      '日期',
      '记账日期',
      '交易日期',
      'Date',
      '交易时间',
      '时间',
    ])!;
    final separateTimeIdx = _findSeparateTimeColumn(headers, dateIdx);
    final accountIdx = _findHeaderIndex(headers, [
      '账户',
      '账户名',
      '账户名称',
      '平台',
      'Account',
    ])!;
    final balanceIdx = _findHeaderIndex(headers, [
      '联机余额',
      '账户余额',
      '本次余额',
      '当前余额',
      '余额',
      '余额(元)',
      '余额（元）',
      '金额',
      '金额(元)',
      'Balance',
    ])!;
    final categoryIdx = _findHeaderIndex(headers, ['大类', '分类', '类型']);

    final rawSnapshots = <String, List<_TimedSnapshot>>{};
    final categoryHints = <String, AssetCategory>{};
    var rawRows = 0;

    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.length <= dateIdx ||
          row.length <= accountIdx ||
          row.length <= balanceIdx) {
        continue;
      }
      final dateParts = _parseRowDateTime(row, dateIdx, separateTimeIdx);
      final accountName = row[accountIdx].trim();
      final cents = _tryParseYuanToCents(row[balanceIdx]);
      if (dateParts == null ||
          accountName.isEmpty ||
          cents == null ||
          cents < 0) {
        continue;
      }
      rawRows++;
      rawSnapshots.putIfAbsent(accountName, () => <_TimedSnapshot>[]).add(
            _TimedSnapshot(
              dateKey: dateParts.dateKey,
              sortStamp: dateParts.sortStamp,
              rowIndex: r,
              balanceCents: cents,
            ),
          );

      if (categoryIdx != null && categoryIdx < row.length) {
        final hint = _parseCategoryHint(row[categoryIdx]);
        if (hint != null) {
          categoryHints[accountName] = hint;
        }
      }
    }

    return _buildHomogeneousResult(
      format: ImportSourceFormat.genericSnapshotLong,
      encoding: encoding,
      rawRecordCount: rawRows,
      rawSnapshots: rawSnapshots,
      categoryHints: categoryHints,
    );
  }

  ParsedImportFile _parseBankStatement({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
    required String fileName,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final dateIdx = _findHeaderIndex(headers, [
      '交易日期',
      '记账日期',
      '日期',
      'Date',
      '交易时间',
      '时间',
    ])!;
    final separateTimeIdx = _findSeparateTimeColumn(headers, dateIdx);
    final balanceIdx = _findHeaderIndex(headers, [
      '联机余额',
      '账户余额',
      '本次余额',
      '当前余额',
      '余额',
      '余额(元)',
      '余额（元）',
      'Balance',
    ])!;

    final inferredName = _inferBankNameFromPreamble(
      rows: rows,
      headerRowIndex: headerRowIndex,
      fileName: fileName,
    );

    final list = <_TimedSnapshot>[];
    var rawRows = 0;
    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.length <= dateIdx || row.length <= balanceIdx) continue;
      final dateParts = _parseRowDateTime(row, dateIdx, separateTimeIdx);
      final cents = _tryParseYuanToCents(row[balanceIdx]);
      if (dateParts == null || cents == null || cents < 0) continue;
      rawRows++;
      list.add(
        _TimedSnapshot(
          dateKey: dateParts.dateKey,
          sortStamp: dateParts.sortStamp,
          rowIndex: r,
          balanceCents: cents,
        ),
      );
    }

    return _buildHomogeneousResult(
      format: ImportSourceFormat.bankStatementWithBalance,
      encoding: encoding,
      rawRecordCount: rawRows,
      rawSnapshots: {inferredName: list},
    );
  }

  ParsedImportFile _parseWechatBill({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final timeIdx = _findHeaderIndex(headers, ['交易时间'])!;
    final typeIdx = _findHeaderIndex(headers, ['交易类型']);
    final directionIdx = _findHeaderIndex(headers, ['收/支'])!;
    final amountIdx = _findHeaderIndex(headers, ['金额(元)', '金额（元）', '金额'])!;
    final payMethodIdx = _findHeaderIndex(headers, ['支付方式'])!;
    final statusIdx = _findHeaderIndex(headers, ['当前状态']);

    final collector = _ModeBCollector();
    var rawRows = 0;
    var skippedNeutral = 0;

    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.length <= timeIdx ||
          row.length <= directionIdx ||
          row.length <= amountIdx) {
        continue;
      }

      final dateParts = _parseDateTimeParts(row[timeIdx]);
      final amountCents = _tryParseYuanToCents(row[amountIdx])?.abs();
      if (dateParts == null || amountCents == null || amountCents == 0) {
        continue;
      }

      final status = statusIdx != null && statusIdx < row.length
          ? row[statusIdx].trim()
          : '';
      if (_isFailedOrClosedStatus(status)) continue;

      final direction = row[directionIdx].trim();
      final txType =
          typeIdx != null && typeIdx < row.length ? row[typeIdx].trim() : '';
      final rawMethod = payMethodIdx < row.length
          ? row[payMethodIdx].trim()
          : '';
      final method = _normalizeChannelName(rawMethod, fallback: '微信零钱');

      rawRows++;
      if (direction == '收入') {
        collector.addDelta(method, dateParts.dateKey, amountCents);
      } else if (direction == '支出') {
        collector.addDelta(method, dateParts.dateKey, -amountCents);
      } else if (txType.contains('零钱充值') || txType == '充值') {
        collector.addDelta('微信零钱', dateParts.dateKey, amountCents);
        if (rawMethod.isNotEmpty && rawMethod != '/' && method != '微信零钱') {
          collector.addDelta(method, dateParts.dateKey, -amountCents);
        }
      } else if (txType.contains('零钱提现') || txType == '提现') {
        collector.addDelta('微信零钱', dateParts.dateKey, -amountCents);
        if (rawMethod.isNotEmpty && rawMethod != '/' && method != '微信零钱') {
          collector.addDelta(method, dateParts.dateKey, amountCents);
        }
      } else if (txType.contains('转入零钱通')) {
        collector.addDelta('微信零钱通', dateParts.dateKey, amountCents);
        if (method != '微信零钱通') {
          collector.addDelta(method, dateParts.dateKey, -amountCents);
        }
      } else if (txType.contains('零钱通转出')) {
        collector.addDelta('微信零钱通', dateParts.dateKey, -amountCents);
        if (method != '微信零钱通') {
          collector.addDelta(method, dateParts.dateKey, amountCents);
        }
      } else {
        skippedNeutral++;
      }
    }

    return collector.toParsedFile(
      format: ImportSourceFormat.wechatBill,
      encoding: encoding,
      rawRecordCount: rawRows,
      skippedNeutralCount: skippedNeutral,
    );
  }

  ParsedImportFile _parseAlipayBill({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final timeIdx = _findHeaderIndex(headers, ['交易时间', '交易创建时间', '付款时间'])!;
    final directionIdx = _findHeaderIndex(headers, ['收/支'])!;
    final amountIdx = _findHeaderIndex(headers, ['金额', '金额(元)', '金额（元）'])!;
    final methodIdx = _findHeaderIndex(headers, ['收/付款方式', '付款方式']);
    final statusIdx = _findHeaderIndex(headers, ['交易状态', '资金状态']);

    final collector = _ModeBCollector();
    var rawRows = 0;
    var skippedNeutral = 0;

    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.length <= timeIdx ||
          row.length <= directionIdx ||
          row.length <= amountIdx) {
        continue;
      }

      final dateParts = _parseDateTimeParts(row[timeIdx]);
      final amountCents = _tryParseYuanToCents(row[amountIdx])?.abs();
      if (dateParts == null || amountCents == null || amountCents == 0) {
        continue;
      }

      final status = statusIdx != null && statusIdx < row.length
          ? row[statusIdx].trim()
          : '';
      if (_isFailedOrClosedStatus(status)) continue;

      final direction = row[directionIdx].trim();
      final rawMethod = methodIdx != null && methodIdx < row.length
          ? row[methodIdx].trim()
          : '';
      final primaryMethod = rawMethod.split('&').first.trim();
      final channel = _normalizeChannelName(primaryMethod, fallback: '支付宝');

      rawRows++;
      if (direction == '收入') {
        collector.addDelta(channel, dateParts.dateKey, amountCents);
      } else if (direction == '支出') {
        collector.addDelta(channel, dateParts.dateKey, -amountCents);
      } else {
        skippedNeutral++;
      }
    }

    return collector.toParsedFile(
      format: ImportSourceFormat.alipayBill,
      encoding: encoding,
      rawRecordCount: rawRows,
      skippedNeutralCount: skippedNeutral,
    );
  }

  static const String _unassignedQianjiAccountName = '未指定账户';

  ParsedImportFile _parseQianjiBill({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String encoding,
  }) {
    final headers = rows[headerRowIndex].map(_cleanHeaderCell).toList();
    final timeIdx = _findHeaderIndex(headers, ['时间'])!;
    final typeIdx = _findHeaderIndex(headers, ['类型'])!;
    final amountIdx = _findHeaderIndex(headers, ['金额'])!;
    final acc1Idx = _findHeaderIndex(headers, ['账户1'])!;
    final acc2Idx = _findHeaderIndex(headers, ['账户2']);
    final feeIdx = _findHeaderIndex(headers, ['手续费']);
    final noteIdx = _findHeaderIndex(headers, ['备注', '说明', 'Note']);

    final eventsByAccount = <String, List<_QianjiEvent>>{};
    var rawRows = 0;
    var skippedNeutral = 0;
    var sawEmptyAcc1 = false;
    String? firstValidStamp;
    String? lastValidStamp;

    for (var r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.length <= timeIdx ||
          row.length <= typeIdx ||
          row.length <= amountIdx ||
          row.length <= acc1Idx) {
        continue;
      }

      final dateParts = _parseDateTimeParts(row[timeIdx]);
      if (dateParts == null) continue;
      firstValidStamp ??= dateParts.sortStamp;
      lastValidStamp = dateParts.sortStamp;

      final txType = row[typeIdx].trim();
      final rawAcc1 = row[acc1Idx].trim();
      final String acc1;
      if (rawAcc1.isEmpty) {
        sawEmptyAcc1 = true;
        acc1 = _unassignedQianjiAccountName;
      } else {
        acc1 = rawAcc1;
      }
      final noteText = noteIdx != null && noteIdx < row.length
          ? row[noteIdx].trim()
          : '';

      final pingzhangMatch =
          noteText.isEmpty ? null : _qianjiPingzhangPattern.firstMatch(noteText);
      if (pingzhangMatch != null) {
        final oldBalanceCents = _tryParseYuanToCents(pingzhangMatch.group(1)!);
        final newBalanceCents = _tryParseYuanToCents(pingzhangMatch.group(2)!);
        if (newBalanceCents != null) {
          rawRows++;
          eventsByAccount.putIfAbsent(acc1, () => <_QianjiEvent>[]).add(
                _QianjiEvent.pingzhang(
                  dateKey: dateParts.dateKey,
                  sortStamp: dateParts.sortStamp,
                  rowIndex: r,
                  oldBalanceCents: oldBalanceCents,
                  newBalanceCents: newBalanceCents,
                ),
              );
          continue;
        }
      }

      final amountCents = _tryParseYuanToCents(row[amountIdx])?.abs();
      if (amountCents == null || amountCents == 0) {
        continue;
      }

      final acc2 = acc2Idx != null && acc2Idx < row.length
          ? row[acc2Idx].trim()
          : '';
      final feeCents = feeIdx != null && feeIdx < row.length
          ? (_tryParseYuanToCents(row[feeIdx])?.abs() ?? 0)
          : 0;

      rawRows++;
      if (txType == '支出') {
        eventsByAccount.putIfAbsent(acc1, () => <_QianjiEvent>[]).add(
              _QianjiEvent.flow(
                dateKey: dateParts.dateKey,
                sortStamp: dateParts.sortStamp,
                rowIndex: r,
                cashDeltaCents: -amountCents,
              ),
            );
      } else if (txType == '收入' || txType == '报销') {
        eventsByAccount.putIfAbsent(acc1, () => <_QianjiEvent>[]).add(
              _QianjiEvent.flow(
                dateKey: dateParts.dateKey,
                sortStamp: dateParts.sortStamp,
                rowIndex: r,
                cashDeltaCents: amountCents,
              ),
            );
      } else if (txType == '转账' || txType == '还款') {
        eventsByAccount.putIfAbsent(acc1, () => <_QianjiEvent>[]).add(
              _QianjiEvent.flow(
                dateKey: dateParts.dateKey,
                sortStamp: dateParts.sortStamp,
                rowIndex: r,
                cashDeltaCents: -(amountCents + feeCents),
              ),
            );
        if (acc2.isNotEmpty) {
          eventsByAccount.putIfAbsent(acc2, () => <_QianjiEvent>[]).add(
                _QianjiEvent.flow(
                  dateKey: dateParts.dateKey,
                  sortStamp: dateParts.sortStamp,
                  rowIndex: r,
                  cashDeltaCents: amountCents,
                ),
              );
        }
      } else {
        skippedNeutral++;
      }
    }

    final isDescendingRows = firstValidStamp != null &&
        lastValidStamp != null &&
        firstValidStamp.compareTo(lastValidStamp) > 0;

    final accounts = <ParsedImportAccount>[];
    final collector = _ModeBCollector();

    for (final entry in eventsByAccount.entries) {
      final events = entry.value;
      final inferred = AccountIconRegistry.inferPresetForName(entry.key);
      final hasNegativePingzhang = events.any(
        (e) =>
            e.isPingzhang &&
            ((e.pingzhangNewCents ?? 0) < 0 ||
                (e.pingzhangOldCents ?? 0) < 0),
      );
      final hasPositivePingzhang = events.any(
        (e) =>
            e.isPingzhang &&
            ((e.pingzhangNewCents ?? 0) > 0 ||
                (e.pingzhangOldCents ?? 0) > 0),
      );
      final isLiability =
          inferred.defaultCategory == AssetCategory.liability ||
              (hasNegativePingzhang && !hasPositivePingzhang);
      final effectiveCategory =
          isLiability ? AssetCategory.liability : inferred.defaultCategory;
      final effectivePreset =
          (isLiability && inferred.iconKey == 'other_liquid')
              ? (AccountIconRegistry.findByKey('credit_card') ?? inferred)
              : inferred;
      final hasPingzhang = events.any((e) => e.isPingzhang);

      if (!hasPingzhang) {
        for (final ev in events) {
          collector.addDelta(entry.key, ev.dateKey, ev.cashDeltaCents);
        }
        continue;
      }

      final snapshots = _buildQianjiReconciledSnapshots(
        events,
        isLiability: isLiability,
        isDescendingRows: isDescendingRows,
      );
      if (snapshots.isEmpty) continue;
      accounts.add(
        ParsedImportAccount(
          sourceName: entry.key,
          suggestedCategory: effectiveCategory,
          suggestedIconKey: effectivePreset.iconKey,
          suggestedAccentColor: effectivePreset.defaultAccentColor,
          rawRowCount: events.length,
          homogeneousSnapshots: snapshots,
          modeBDailyDeltas: const <ModeBDailyDelta>[],
          isUnassignedAccount:
              sawEmptyAcc1 && entry.key == _unassignedQianjiAccountName,
        ),
      );
    }

    if (collector.hasData) {
      final flowFile = collector.toParsedFile(
        format: ImportSourceFormat.qianjiBill,
        encoding: encoding,
        rawRecordCount: rawRows,
        skippedNeutralCount: skippedNeutral,
        unassignedAccountNames: sawEmptyAcc1
            ? const {_unassignedQianjiAccountName}
            : const <String>{},
      );
      accounts.addAll(flowFile.accounts);
    }

    if (accounts.isEmpty) {
      throw const TabularImportException('钱迹账单中未识别到有效余额或流水记录');
    }

    final orderedAccounts = <ParsedImportAccount>[
      ...accounts.where((a) => !a.isUnassignedAccount),
      ...accounts.where((a) => a.isUnassignedAccount),
    ];

    return ParsedImportFile(
      format: ImportSourceFormat.qianjiBill,
      encoding: encoding,
      rawRecordCount: rawRows,
      skippedNeutralCount: skippedNeutral,
      accounts: orderedAccounts,
    );
  }

  ParsedImportFile _buildHomogeneousResult({
    required ImportSourceFormat format,
    required String encoding,
    required int rawRecordCount,
    required Map<String, List<_TimedSnapshot>> rawSnapshots,
    Map<String, AssetCategory> categoryHints = const <String, AssetCategory>{},
  }) {
    final accounts = <ParsedImportAccount>[];
    for (final entry in rawSnapshots.entries) {
      final list = entry.value;
      final isDescending = list.length >= 2 &&
          list.first.sortStamp.compareTo(list.last.sortStamp) > 0;
      final collapsed = _collapseHomogeneousSameDay(
        list,
        isDescendingRows: isDescending,
      );
      if (collapsed.isEmpty) continue;
      final hint = categoryHints[entry.key];
      final inferred = AccountIconRegistry.inferPresetForName(
        entry.key,
        categoryHint: hint,
      );
      accounts.add(
        ParsedImportAccount(
          sourceName: entry.key,
          suggestedCategory: hint ?? inferred.defaultCategory,
          suggestedIconKey: inferred.iconKey,
          suggestedAccentColor: inferred.defaultAccentColor,
          rawRowCount: entry.value.length,
          homogeneousSnapshots: collapsed,
          modeBDailyDeltas: const <ModeBDailyDelta>[],
        ),
      );
    }

    if (accounts.isEmpty) {
      throw const TabularImportException('表格中未找到包含有效日期与金额的账户记录');
    }

    return ParsedImportFile(
      format: format,
      encoding: encoding,
      rawRecordCount: rawRecordCount,
      skippedNeutralCount: 0,
      accounts: accounts,
    );
  }

  /// Collapses same-day records into the single latest snapshot of that day.
  static List<ImportedDaySnapshot> _collapseHomogeneousSameDay(
    List<_TimedSnapshot> entries, {
    bool isDescendingRows = false,
  }) {
    if (entries.isEmpty) return const <ImportedDaySnapshot>[];
    final sorted = List<_TimedSnapshot>.from(entries)
      ..sort((a, b) {
        final dateCmp = a.dateKey.compareTo(b.dateKey);
        if (dateCmp != 0) return dateCmp;
        final stampCmp = a.sortStamp.compareTo(b.sortStamp);
        if (stampCmp != 0) return stampCmp;
        return isDescendingRows
            ? b.rowIndex.compareTo(a.rowIndex)
            : a.rowIndex.compareTo(b.rowIndex);
      });

    final byDate = <String, int>{};
    for (final item in sorted) {
      byDate[item.dateKey] = item.balanceCents;
    }

    final dates = byDate.keys.toList()..sort();
    return [
      for (final d in dates)
        ImportedDaySnapshot(dateKey: d, balanceCents: byDate[d]!),
    ];
  }

  /// Compacts consecutive unchanged balances while preserving boundary days and
  /// all [alwaysKeepDates].
  static List<ImportedDaySnapshot> _compactConstantSnapshots(
    List<ImportedDaySnapshot> sortedSnapshots, {
    Set<String> alwaysKeepDates = const <String>{},
  }) {
    if (sortedSnapshots.length <= 2) return sortedSnapshots;
    final out = <ImportedDaySnapshot>[sortedSnapshots.first];
    for (var i = 1; i < sortedSnapshots.length - 1; i++) {
      final curr = sortedSnapshots[i];
      if (alwaysKeepDates.contains(curr.dateKey) ||
          curr.balanceCents != out.last.balanceCents) {
        out.add(curr);
      }
    }
    if (sortedSnapshots.last.dateKey != out.last.dateKey) {
      out.add(sortedSnapshots.last);
    }
    return out;
  }

  static List<ImportedDaySnapshot> _buildQianjiReconciledSnapshots(
    List<_QianjiEvent> rawEvents, {
    required bool isLiability,
    bool isDescendingRows = false,
  }) {
    final sorted = List<_QianjiEvent>.of(rawEvents)
      ..sort((a, b) {
        final stampCmp = a.sortStamp.compareTo(b.sortStamp);
        if (stampCmp != 0) return stampCmp;
        return isDescendingRows
            ? b.rowIndex.compareTo(a.rowIndex)
            : a.rowIndex.compareTo(b.rowIndex);
      });

    final firstIdx = sorted.indexWhere((e) => e.isPingzhang);
    if (firstIdx < 0) return const [];

    int normalizePingzhangBalance(int rawCents) => isLiability
        ? (rawCents < 0 ? -rawCents : 0)
        : (rawCents < 0 ? 0 : rawCents);

    final int? firstOpeningCents =
        (firstIdx == 0 && sorted.first.pingzhangOldCents != null)
            ? normalizePingzhangBalance(sorted.first.pingzhangOldCents!)
            : null;

    final hasAnyFlow = sorted.any((e) => !e.isPingzhang);
    if (!hasAnyFlow) {
      final collapsed = _collapseHomogeneousSameDay(
        [
          for (final e in sorted)
            _TimedSnapshot(
              dateKey: e.dateKey,
              sortStamp: e.sortStamp,
              rowIndex: e.rowIndex,
              balanceCents: normalizePingzhangBalance(e.pingzhangNewCents!),
            ),
        ],
        isDescendingRows: isDescendingRows,
      );
      if (firstOpeningCents == null || collapsed.isEmpty) return collapsed;
      return [
        ImportedDaySnapshot(
          dateKey: collapsed.first.dateKey,
          balanceCents: collapsed.first.balanceCents,
          previousBalanceCents: firstOpeningCents,
        ),
        ...collapsed.skip(1),
      ];
    }

    final dailyClosing = <String, int>{};
    final anchorDates = <String>{};
    int signedFlow(_QianjiEvent e) =>
        isLiability ? -e.cashDeltaCents : e.cashDeltaCents;

    // 1. Replay forward from the first 平账 anchor through all subsequent events.
    var running =
        normalizePingzhangBalance(sorted[firstIdx].pingzhangNewCents!);
    dailyClosing[sorted[firstIdx].dateKey] = running;
    anchorDates.add(sorted[firstIdx].dateKey);

    for (var i = firstIdx + 1; i < sorted.length; i++) {
      final ev = sorted[i];
      if (ev.isPingzhang) {
        running = normalizePingzhangBalance(ev.pingzhangNewCents!);
        anchorDates.add(ev.dateKey);
      } else {
        running += signedFlow(ev);
        if (running < 0) running = 0;
      }
      dailyClosing[ev.dateKey] = running;
    }

    // 2. Walk backward for any flow events strictly preceding the first 平账 anchor.
    if (firstIdx > 0) {
      final firstDate = sorted[firstIdx].dateKey;
      var backRunning = normalizePingzhangBalance(
        sorted[firstIdx].pingzhangOldCents ??
            sorted[firstIdx].pingzhangNewCents!,
      );
      final preDateDeltas = <String, int>{};

      for (var i = firstIdx - 1; i >= 0; i--) {
        final ev = sorted[i];
        final delta = signedFlow(ev);
        if (ev.dateKey == firstDate) {
          backRunning -= delta;
        } else {
          preDateDeltas[ev.dateKey] =
              (preDateDeltas[ev.dateKey] ?? 0) + delta;
        }
      }

      final preDatesDesc = preDateDeltas.keys.toList()
        ..sort((a, b) => b.compareTo(a));
      for (final d in preDatesDesc) {
        dailyClosing[d] = backRunning < 0 ? 0 : backRunning;
        backRunning -= preDateDeltas[d]!;
        final prevDate = DateKey.addDays(d, -1);
        dailyClosing.putIfAbsent(
          prevDate,
          () => backRunning < 0 ? 0 : backRunning,
        );
      }
    }

    final sortedDates = dailyClosing.keys.toList()..sort();
    final full = [
      for (final d in sortedDates)
        ImportedDaySnapshot(dateKey: d, balanceCents: dailyClosing[d]!),
    ];
    final compacted =
        _compactConstantSnapshots(full, alwaysKeepDates: anchorDates);
    if (firstOpeningCents == null || compacted.isEmpty) return compacted;
    return [
      ImportedDaySnapshot(
        dateKey: compacted.first.dateKey,
        balanceCents: compacted.first.balanceCents,
        previousBalanceCents: firstOpeningCents,
      ),
      ...compacted.skip(1),
    ];
  }

  static String _cleanHeaderCell(String raw) {
    return raw.replaceFirst('\uFEFF', '').trim();
  }

  static bool _hasHeader(List<String> headers, String target) {
    return headers.any((h) => h == target);
  }

  static bool _hasAllHeaders(List<String> headers, List<String> required) {
    return required.every((r) => _hasHeader(headers, r));
  }

  static int? _findHeaderIndex(List<String> headers, List<String> candidates) {
    for (final candidate in candidates) {
      final idx = headers.indexOf(candidate);
      if (idx >= 0) return idx;
    }
    return null;
  }

  static int? _tryParseYuanToCents(String raw) {
    var cleaned = raw
        .trim()
        .replaceAll('¥', '')
        .replaceAll('￥', '')
        .replaceAll('元', '')
        .replaceAll('RMB', '')
        .replaceAll('CNY', '')
        .trim();
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '--') return null;

    var negative = false;
    if (cleaned.startsWith('-') || cleaned.startsWith('－')) {
      negative = true;
      cleaned = cleaned.substring(1).trim();
    } else if (cleaned.startsWith('+') || cleaned.startsWith('＋')) {
      cleaned = cleaned.substring(1).trim();
    }
    final cents = MoneyParser.tryParseToCents(cleaned);
    if (cents == null) return null;
    return negative ? -cents : cents;
  }

  static int? _findSeparateTimeColumn(List<String> headers, int dateIdx) {
    final candidate = _findHeaderIndex(headers, ['交易时间', '时间']);
    if (candidate == null || candidate == dateIdx) return null;
    return candidate;
  }

  static _ParsedDateParts? _parseRowDateTime(
    List<String> row,
    int dateIdx,
    int? separateTimeIdx,
  ) {
    final rawDate = row[dateIdx].trim();
    if (separateTimeIdx != null &&
        separateTimeIdx < row.length &&
        !rawDate.contains(':')) {
      final rawTime = row[separateTimeIdx].trim();
      if (rawTime.isNotEmpty) {
        final combined = _parseDateTimeParts('$rawDate $rawTime');
        if (combined != null) return combined;
      }
    }
    return _parseDateTimeParts(rawDate);
  }

  static _ParsedDateParts? _parseDateTimeParts(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final match = _dateTimePattern.firstMatch(trimmed);
    if (match != null) {
      final y = match.group(1)!.padLeft(4, '0');
      final m = match.group(2)!.padLeft(2, '0');
      final d = match.group(3)!.padLeft(2, '0');
      final dateKey = '$y-$m-$d';
      try {
        DateKey.parse(dateKey);
      } on FormatException {
        return null;
      }
      final hh = (match.group(4) ?? '00').padLeft(2, '0');
      final mm = (match.group(5) ?? '00').padLeft(2, '0');
      final ss = (match.group(6) ?? '00').padLeft(2, '0');
      return _ParsedDateParts(dateKey: dateKey, sortStamp: '$dateKey $hh:$mm:$ss');
    }

    final compactMatch = _compactDatePattern.firstMatch(trimmed);
    if (compactMatch != null) {
      final dateKey =
          '${compactMatch.group(1)!}-${compactMatch.group(2)!}-${compactMatch.group(3)!}';
      try {
        DateKey.parse(dateKey);
      } on FormatException {
        return null;
      }
      return _ParsedDateParts(dateKey: dateKey, sortStamp: '$dateKey 00:00:00');
    }

    return null;
  }

  static AssetCategory? _parseCategoryHint(String raw) {
    final v = raw.trim().toLowerCase();
    if (v.isEmpty) return null;
    if (v.contains('投资') || v.contains('理财') || v == 'investment') {
      return AssetCategory.investment;
    }
    if (v.contains('负债') || v.contains('信用') || v == 'liability') {
      return AssetCategory.liability;
    }
    if (v.contains('流动') || v.contains('资金') || v == 'liquid') {
      return AssetCategory.liquid;
    }
    return null;
  }

  static bool _isFailedOrClosedStatus(String status) {
    if (status.isEmpty) return false;
    return status.contains('交易关闭') ||
        status.contains('失败') ||
        status.contains('未支付') ||
        status.contains('已撤销') ||
        status.contains('等待付款');
  }

  static String _normalizeChannelName(
    String raw, {
    required String fallback,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return fallback;
    if (trimmed == '零钱') return '微信零钱';
    if (trimmed == '零钱通') return '微信零钱通';
    if (trimmed == '账户余额' || trimmed == '余额') {
      return fallback.contains('支付宝') ? '支付宝余额' : fallback;
    }
    return trimmed;
  }

  static String _inferBankNameFromPreamble({
    required List<List<String>> rows,
    required int headerRowIndex,
    required String fileName,
  }) {
    for (var r = 0; r < headerRowIndex; r++) {
      final line = rows[r].join(' ');
      for (final preset in AccountIconRegistry.bankPresets) {
        if (line.contains(preset.label)) {
          return preset.label;
        }
      }
    }
    final dot = fileName.lastIndexOf('.');
    final base = (dot > 0 ? fileName.substring(0, dot) : fileName).trim();
    return base.isEmpty ? '银行卡对账单' : base;
  }
}

final class _DetectedHeader {
  const _DetectedHeader(this.format, this.headerRowIndex);

  final ImportSourceFormat format;
  final int headerRowIndex;
}

final class _ParsedDateParts {
  const _ParsedDateParts({
    required this.dateKey,
    required this.sortStamp,
  });

  final String dateKey;
  final String sortStamp;
}

final class _TimedSnapshot {
  const _TimedSnapshot({
    required this.dateKey,
    required this.sortStamp,
    required this.rowIndex,
    required this.balanceCents,
  });

  final String dateKey;
  final String sortStamp;
  final int rowIndex;
  final int balanceCents;
}

final class _QianjiEvent {
  const _QianjiEvent._({
    required this.dateKey,
    required this.sortStamp,
    required this.rowIndex,
    required this.isPingzhang,
    this.pingzhangOldCents,
    this.pingzhangNewCents,
    this.cashDeltaCents = 0,
  });

  factory _QianjiEvent.pingzhang({
    required String dateKey,
    required String sortStamp,
    required int rowIndex,
    required int? oldBalanceCents,
    required int newBalanceCents,
  }) =>
      _QianjiEvent._(
        dateKey: dateKey,
        sortStamp: sortStamp,
        rowIndex: rowIndex,
        isPingzhang: true,
        pingzhangOldCents: oldBalanceCents,
        pingzhangNewCents: newBalanceCents,
      );

  factory _QianjiEvent.flow({
    required String dateKey,
    required String sortStamp,
    required int rowIndex,
    required int cashDeltaCents,
  }) =>
      _QianjiEvent._(
        dateKey: dateKey,
        sortStamp: sortStamp,
        rowIndex: rowIndex,
        isPingzhang: false,
        cashDeltaCents: cashDeltaCents,
      );

  final String dateKey;
  final String sortStamp;
  final int rowIndex;
  final bool isPingzhang;
  final int? pingzhangOldCents;
  final int? pingzhangNewCents;
  final int cashDeltaCents;
}

final class _ModeBCollector {
  final Map<String, Map<String, int>> _deltas = <String, Map<String, int>>{};
  final Map<String, Map<String, int>> _counts = <String, Map<String, int>>{};
  final Map<String, int> _rawCounts = <String, int>{};

  bool get hasData => _deltas.isNotEmpty;

  void addDelta(String accountName, String dateKey, int deltaCents) {
    final dayMap = _deltas.putIfAbsent(accountName, () => <String, int>{});
    dayMap[dateKey] = (dayMap[dateKey] ?? 0) + deltaCents;

    final cntMap = _counts.putIfAbsent(accountName, () => <String, int>{});
    cntMap[dateKey] = (cntMap[dateKey] ?? 0) + 1;

    _rawCounts[accountName] = (_rawCounts[accountName] ?? 0) + 1;
  }

  ParsedImportFile toParsedFile({
    required ImportSourceFormat format,
    required String encoding,
    required int rawRecordCount,
    required int skippedNeutralCount,
    Set<String> unassignedAccountNames = const <String>{},
  }) {
    final accounts = <ParsedImportAccount>[];
    for (final entry in _deltas.entries) {
      final dates = entry.value.keys.toList()..sort();
      if (dates.isEmpty) continue;
      final dailyList = [
        for (final d in dates)
          ModeBDailyDelta(
            dateKey: d,
            cashFlowDeltaCents: entry.value[d]!,
            transactionCount: _counts[entry.key]![d]!,
          ),
      ];
      final inferred = AccountIconRegistry.inferPresetForName(entry.key);
      accounts.add(
        ParsedImportAccount(
          sourceName: entry.key,
          suggestedCategory: inferred.defaultCategory,
          suggestedIconKey: inferred.iconKey,
          suggestedAccentColor: inferred.defaultAccentColor,
          rawRowCount: _rawCounts[entry.key] ?? 0,
          homogeneousSnapshots: const <ImportedDaySnapshot>[],
          modeBDailyDeltas: dailyList,
          isUnassignedAccount: unassignedAccountNames.contains(entry.key),
        ),
      );
    }

    if (accounts.isEmpty) {
      throw const TabularImportException('账单中未识别到有效收支流水');
    }

    return ParsedImportFile(
      format: format,
      encoding: encoding,
      rawRecordCount: rawRecordCount,
      skippedNeutralCount: skippedNeutralCount,
      accounts: accounts,
    );
  }
}
