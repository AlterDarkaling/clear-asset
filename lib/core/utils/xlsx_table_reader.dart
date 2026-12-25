import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Thrown when an `.xlsx` archive cannot be decoded as a valid workbook.
final class XlsxFormatException implements FormatException {
  const XlsxFormatException(this.message);

  @override
  final String message;

  @override
  String get source => '';

  @override
  int? get offset => null;

  @override
  String toString() => 'XlsxFormatException: $message';
}

/// Pure-Dart `.xlsx` spreadsheet reader tailored for modern WeChat bill exports
/// and custom asset balance workbooks.
final class XlsxTableReader {
  const XlsxTableReader._();

  static const int maxFileBytes = 20 * 1024 * 1024;
  static const int maxArchiveEntries = 200;
  static const int maxEntryUncompressedBytes = 20 * 1024 * 1024;
  static const int maxTotalUncompressedBytes = 50 * 1024 * 1024;
  static const int maxCompressionRatio = 100;
  static const int maxRows = 100000;
  static const int maxColumns = 256;

  /// Returns `true` when [bytes] begins with the PKZIP local-file header.
  static bool isZipBytes(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        (bytes[2] == 0x03 || bytes[2] == 0x05 || bytes[2] == 0x07) &&
        (bytes[3] == 0x04 || bytes[3] == 0x06 || bytes[3] == 0x08);
  }

  /// Reads the first worksheet from an `.xlsx` file into string rows.
  ///
  /// Sparse cell references (`r="C17"`) are mapped to exact 0-based column
  /// indices so missing blank cells never shift subsequent columns.
  static List<List<String>> readRows(Uint8List bytes) {
    if (bytes.length > maxFileBytes) {
      throw const XlsxFormatException('.xlsx 文件超过 20MB 限制，已拒绝导入');
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object catch (error) {
      throw XlsxFormatException('无法解压 .xlsx 文件：$error');
    }

    if (archive.files.length > maxArchiveEntries) {
      throw const XlsxFormatException('.xlsx 压缩包条目过多，疑似异常文件');
    }

    var totalUncompressed = 0;
    final filesByPath = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (file.isSymbolicLink) {
        throw const XlsxFormatException('.xlsx 文件包含非法符号链接条目');
      }
      if (!file.isFile) continue;
      if (file.size < 0 || file.size > maxEntryUncompressedBytes) {
        throw const XlsxFormatException('.xlsx 解压内容超过 20MB 安全上限');
      }
      totalUncompressed += file.size;
      if (totalUncompressed > maxTotalUncompressedBytes) {
        throw const XlsxFormatException('.xlsx 总解压体积超过 50MB 安全上限');
      }
      if (bytes.isNotEmpty &&
          file.size > 1024 * 1024 &&
          file.size > bytes.length * maxCompressionRatio) {
        throw const XlsxFormatException('.xlsx 压缩比异常，疑似压缩炸弹');
      }
      filesByPath[_normalizeZipPath(file.name)] = file;
    }

    final sharedStrings = _readSharedStrings(filesByPath['xl/sharedStrings.xml']);
    final dateStyleIndices = _readDateStyleIndices(filesByPath['xl/styles.xml']);
    final sheetPath = _resolveFirstSheetPath(filesByPath);
    if (sheetPath == null) {
      throw const XlsxFormatException('.xlsx 文件中未找到任何工作表');
    }

    final sheetFile = filesByPath[sheetPath]!;
    final sheetXml = _parseXml(sheetFile, '工作表 XML 解析失败');

    final rows = <List<String>>[];
    for (final rowEl in sheetXml.findAllElements('row')) {
      if (rows.length >= maxRows) {
        throw const XlsxFormatException('.xlsx 行数超过 100,000 行上限');
      }
      final rowValues = <String>[];
      for (final cellEl in rowEl.findElements('c')) {
        final ref = cellEl.getAttribute('r');
        final colIndex = ref != null ? _columnIndexFromRef(ref) : rowValues.length;
        if (colIndex >= maxColumns) {
          throw const XlsxFormatException('.xlsx 列数超过 256 列上限');
        }
        while (rowValues.length <= colIndex) {
          rowValues.add('');
        }
        rowValues[colIndex] = _extractCellValue(
          cellEl,
          sharedStrings: sharedStrings,
          dateStyleIndices: dateStyleIndices,
        );
      }
      rows.add(rowValues);
    }

    while (rows.isNotEmpty && rows.last.every((c) => c.trim().isEmpty)) {
      rows.removeLast();
    }
    return rows;
  }

  static String _normalizeZipPath(String path) {
    final raw = path.replaceAll('\\', '/');
    final segments = <String>[];
    for (final seg in raw.split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (segments.isNotEmpty) segments.removeLast();
        continue;
      }
      segments.add(seg);
    }
    return segments.join('/');
  }

  static XmlDocument _parseXml(ArchiveFile file, String errorContext) {
    if (file.size < 0 || file.size > maxEntryUncompressedBytes) {
      throw XlsxFormatException('$errorContext：条目超过 20MB 安全上限');
    }
    try {
      final raw = file.content as List<int>;
      if (raw.length > maxEntryUncompressedBytes) {
        throw XlsxFormatException('$errorContext：实际解压内容超过 20MB 安全上限');
      }
      final content = utf8.decode(raw);
      return XmlDocument.parse(content);
    } on XlsxFormatException {
      rethrow;
    } on Object catch (error) {
      throw XlsxFormatException('$errorContext：$error');
    }
  }

  static List<String> _readSharedStrings(ArchiveFile? file) {
    if (file == null) return const <String>[];
    final doc = _parseXml(file, 'sharedStrings 解析失败');
    final result = <String>[];
    for (final si in doc.findAllElements('si')) {
      final buffer = StringBuffer();
      for (final t in si.findAllElements('t')) {
        buffer.write(t.innerText);
      }
      result.add(buffer.toString());
    }
    return result;
  }

  static Set<int> _readDateStyleIndices(ArchiveFile? file) {
    if (file == null) return const <int>{};
    try {
      final doc = _parseXml(file, 'styles 解析失败');
      final customDateFmtIds = <int>{};
      for (final numFmt in doc.findAllElements('numFmt')) {
        final id = int.tryParse(numFmt.getAttribute('numFmtId') ?? '');
        final code = (numFmt.getAttribute('formatCode') ?? '').toLowerCase();
        if (id != null &&
            (code.contains('yy') || code.contains('mm') || code.contains('dd')) &&
            !code.contains('#') &&
            !code.contains('0.00')) {
          customDateFmtIds.add(id);
        }
      }

      const builtinDateIds = <int>{
        14, 15, 16, 17, 18, 19, 20, 21, 22, 45, 46, 47,
      };
      final dateIndices = <int>{};
      final cellXfs = doc.findAllElements('cellXfs').firstOrNull;
      if (cellXfs != null) {
        var idx = 0;
        for (final xf in cellXfs.findElements('xf')) {
          final fmtId = int.tryParse(xf.getAttribute('numFmtId') ?? '');
          if (fmtId != null &&
              (builtinDateIds.contains(fmtId) || customDateFmtIds.contains(fmtId))) {
            dateIndices.add(idx);
          }
          idx++;
        }
      }
      return dateIndices;
    } on Object {
      return const <int>{};
    }
  }

  static String? _resolveFirstSheetPath(Map<String, ArchiveFile> filesByPath) {
    final workbookFile = filesByPath['xl/workbook.xml'];
    final relsFile = filesByPath['xl/_rels/workbook.xml.rels'];
    if (workbookFile != null && relsFile != null) {
      try {
        final wbDoc = _parseXml(workbookFile, 'workbook.xml 解析失败');
        final relsDoc = _parseXml(relsFile, 'workbook.xml.rels 解析失败');
        final firstSheet = wbDoc.findAllElements('sheet').firstOrNull;
        final rid = firstSheet?.getAttribute('r:id') ??
            firstSheet?.getAttribute('id');
        if (rid != null) {
          for (final rel in relsDoc.findAllElements('Relationship')) {
            if (rel.getAttribute('Id') == rid) {
              final rawTarget = rel.getAttribute('Target') ?? '';
              final resolved = rawTarget.startsWith('/')
                  ? _normalizeZipPath(rawTarget)
                  : _normalizeZipPath('xl/$rawTarget');
              if (filesByPath.containsKey(resolved)) {
                return resolved;
              }
            }
          }
        }
      } on Object {
        // Fallback to standard sheet1 path below.
      }
    }

    if (filesByPath.containsKey('xl/worksheets/sheet1.xml')) {
      return 'xl/worksheets/sheet1.xml';
    }
    final sheetCandidates = filesByPath.keys
        .where((k) => k.startsWith('xl/worksheets/') && k.endsWith('.xml'))
        .toList()
      ..sort();
    return sheetCandidates.firstOrNull;
  }

  static int _columnIndexFromRef(String ref) {
    var col = 0;
    var letters = 0;
    for (var i = 0; i < ref.length; i++) {
      final code = ref.codeUnitAt(i);
      if (code >= 65 && code <= 90) {
        letters++;
        if (letters > 3) {
          throw const XlsxFormatException('.xlsx 单元格列引用超出安全范围');
        }
        col = col * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        letters++;
        if (letters > 3) {
          throw const XlsxFormatException('.xlsx 单元格列引用超出安全范围');
        }
        col = col * 26 + (code - 96);
      } else {
        break;
      }
    }
    final index = col > 0 ? col - 1 : 0;
    if (index >= maxColumns) {
      throw const XlsxFormatException('.xlsx 列数超过 256 列上限');
    }
    return index;
  }

  static String _extractCellValue(
    XmlElement cellEl, {
    required List<String> sharedStrings,
    required Set<int> dateStyleIndices,
  }) {
    final type = cellEl.getAttribute('t');
    if (type == 'inlineStr') {
      final isEl = cellEl.findElements('is').firstOrNull;
      if (isEl == null) return '';
      return isEl.findAllElements('t').map((e) => e.innerText).join();
    }

    final valueText = cellEl.findElements('v').firstOrNull?.innerText ?? '';
    if (valueText.isEmpty) return '';

    if (type == 's') {
      final idx = int.tryParse(valueText);
      if (idx != null && idx >= 0 && idx < sharedStrings.length) {
        return sharedStrings[idx];
      }
      return '';
    }

    if (type == 'str' || type == 'e') {
      return valueText;
    }

    if (type == 'b') {
      return valueText == '1' ? 'TRUE' : 'FALSE';
    }

    final styleIdx = int.tryParse(cellEl.getAttribute('s') ?? '');
    if (styleIdx != null && dateStyleIndices.contains(styleIdx)) {
      final serial = double.tryParse(valueText);
      if (serial != null && serial >= 20000 && serial <= 80000) {
        return _formatExcelSerial(serial);
      }
    }
    return valueText;
  }

  static String _formatExcelSerial(double serial) {
    final wholeDays = serial.floor();
    final fraction = serial - wholeDays;
    final totalSeconds = (fraction * 86400).round();
    final epoch = DateTime.utc(1899, 12, 30);
    final dt = epoch.add(Duration(days: wholeDays, seconds: totalSeconds));
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    if (totalSeconds == 0) {
      return '$y-$m-$d';
    }
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm:$ss';
  }
}
