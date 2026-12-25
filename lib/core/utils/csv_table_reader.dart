import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

/// Result of decoding raw CSV bytes with automatic UTF-8 / GBK detection.
final class CsvDecodeResult {
  const CsvDecodeResult({
    required this.text,
    required this.encoding,
  });

  final String text;
  final String encoding;
}

/// RFC-4180 compliant CSV decoder & parser supporting UTF-8, UTF-8 BOM, and
/// GBK (commonly produced by Alipay desktop/mobile CSV exports).
final class CsvTableReader {
  const CsvTableReader._();

  static const int maxFileBytes = 20 * 1024 * 1024;
  static const int maxRows = 100000;
  static const int maxColumns = 256;

  /// Decodes raw [bytes] trying strict UTF-8 (after stripping optional BOM)
  /// first and falling back to GBK when non-UTF-8 byte sequences appear.
  static CsvDecodeResult detectAndDecode(Uint8List bytes) {
    if (bytes.length > maxFileBytes) {
      throw const FormatException('.csv 文件超过 20MB 限制，已拒绝导入');
    }
    var slice = bytes;
    if (slice.length >= 3 &&
        slice[0] == 0xEF &&
        slice[1] == 0xBB &&
        slice[2] == 0xBF) {
      slice = slice.sublist(3);
    }

    try {
      final decoded = utf8.decode(slice, allowMalformed: false);
      return CsvDecodeResult(text: decoded, encoding: 'UTF-8');
    } on FormatException {
      final decoded = gbk.decode(slice);
      return CsvDecodeResult(text: decoded, encoding: 'GBK');
    }
  }

  /// Convenience wrapper returning only the decoded text.
  static String decodeText(Uint8List bytes) => detectAndDecode(bytes).text;

  /// Parses [text] into a list of string rows using RFC-4180 quoting rules.
  static List<List<String>> parseRows(String text) {
    final normalized = text.startsWith('\uFEFF') ? text.substring(1) : text;
    if (normalized.isEmpty) return const <List<String>>[];

    final rows = <List<String>>[];
    var currentRow = <String>[];
    final cell = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < normalized.length; i++) {
      final ch = normalized[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < normalized.length && normalized[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(ch);
        }
        continue;
      }

      if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        if (currentRow.length >= maxColumns) {
          throw const FormatException('.csv 列数超过 256 列上限');
        }
        currentRow.add(cell.toString());
        cell.clear();
      } else if (ch == '\r') {
        if (i + 1 < normalized.length && normalized[i + 1] == '\n') {
          i++;
        }
        currentRow.add(cell.toString());
        cell.clear();
        if (rows.length >= maxRows) {
          throw const FormatException('.csv 行数超过 100,000 行上限');
        }
        rows.add(currentRow);
        currentRow = <String>[];
      } else if (ch == '\n') {
        currentRow.add(cell.toString());
        cell.clear();
        if (rows.length >= maxRows) {
          throw const FormatException('.csv 行数超过 100,000 行上限');
        }
        rows.add(currentRow);
        currentRow = <String>[];
      } else {
        cell.write(ch);
      }
    }

    if (cell.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(cell.toString());
      rows.add(currentRow);
    }

    // Drop completely empty trailing rows while preserving header/data positions.
    while (rows.isNotEmpty && rows.last.every((c) => c.trim().isEmpty)) {
      rows.removeLast();
    }
    return rows;
  }

  /// Decodes raw bytes and parses them into table rows.
  static ({List<List<String>> rows, String encoding}) readBytes(
    Uint8List bytes,
  ) {
    final decoded = detectAndDecode(bytes);
    return (rows: parseRows(decoded.text), encoding: decoded.encoding);
  }
}
