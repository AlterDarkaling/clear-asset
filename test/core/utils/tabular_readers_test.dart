import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:charset/charset.dart';
import 'package:clear_asset/core/utils/csv_table_reader.dart';
import 'package:clear_asset/core/utils/xlsx_table_reader.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _buildSyntheticXlsx({
  required List<String> sharedStrings,
  required String sheetXml,
  String? stylesXml,
}) {
  final archive = Archive();

  void addXml(String path, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addXml(
    'xl/workbook.xml',
    '<?xml version="1.0" encoding="UTF-8"?>'
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
    '<sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets>'
    '</workbook>',
  );
  addXml(
    'xl/_rels/workbook.xml.rels',
    '<?xml version="1.0" encoding="UTF-8"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
    '</Relationships>',
  );

  final ssBuffer = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8"?>')
    ..write(
      '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    );
  for (final s in sharedStrings) {
    ssBuffer.write('<si><t>$s</t></si>');
  }
  ssBuffer.write('</sst>');
  addXml('xl/sharedStrings.xml', ssBuffer.toString());

  if (stylesXml != null) {
    addXml('xl/styles.xml', stylesXml);
  }
  addXml('xl/worksheets/sheet1.xml', sheetXml);

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('CsvTableReader', () {
    test('decodes UTF-8 BOM and falls back to GBK cleanly', () {
      const sample = '交易时间,收/支,金额(元),支付方式\r\n2026-12-10 12:00:00,支出,35.50,零钱';
      final utf8BomBytes = Uint8List.fromList([
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode(sample),
      ]);
      final utf8Res = CsvTableReader.readBytes(utf8BomBytes);
      expect(utf8Res.encoding, 'UTF-8');
      expect(utf8Res.rows.length, 2);
      expect(utf8Res.rows[0][0], '交易时间');

      final gbkBytes = Uint8List.fromList(gbk.encode(sample));
      final gbkRes = CsvTableReader.readBytes(gbkBytes);
      expect(gbkRes.encoding, 'GBK');
      expect(gbkRes.rows[1][1], '支出');
      expect(gbkRes.rows[1][3], '零钱');
    });

    test('parses RFC-4180 quoted commas, escaped quotes, and multiline cells', () {
      const csv =
          '时间,备注,金额\n'
          '2026-12-10,"午餐, ""双拼""\n加汤","1,234.50"\r\n\r\n';
      final rows = CsvTableReader.parseRows(csv);
      expect(rows.length, 2);
      expect(rows[1][0], '2026-12-10');
      expect(rows[1][1], '午餐, "双拼"\n加汤');
      expect(rows[1][2], '1,234.50');
    });
  });

  group('XlsxTableReader', () {
    test('reads shared strings, sparse columns, inline strings, and Excel date serials', () {
      final bytes = _buildSyntheticXlsx(
        sharedStrings: ['交易时间', '收/支', '支付方式', '支出', '零钱'],
        stylesXml:
            '<?xml version="1.0" encoding="UTF-8"?>'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<cellXfs count="2">'
            '<xf numFmtId="0"/>'
            '<xf numFmtId="22"/>'
            '</cellXfs>'
            '</styleSheet>',
        sheetXml:
            '<?xml version="1.0" encoding="UTF-8"?>'
            '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<sheetData>'
            '<row r="1">'
            '<c r="A1" t="s"><v>0</v></c>'
            '<c r="C1" t="s"><v>1</v></c>'
            '<c r="D1" t="inlineStr"><is><t>金额(元)</t></is></c>'
            '<c r="E1" t="s"><v>2</v></c>'
            '</row>'
            '<row r="2">'
            '<c r="A2" s="1"><v>46368.5</v></c>'
            '<c r="C2" t="s"><v>3</v></c>'
            '<c r="D2"><v>42.50</v></c>'
            '<c r="E2" t="s"><v>4</v></c>'
            '</row>'
            '</sheetData>'
            '</worksheet>',
      );

      expect(XlsxTableReader.isZipBytes(bytes), isTrue);
      final rows = XlsxTableReader.readRows(bytes);
      expect(rows.length, 2);
      expect(rows[0], ['交易时间', '', '收/支', '金额(元)', '支付方式']);
      // 46368.5 days from 1899-12-30 -> 2026-12-12 12:00:00
      expect(rows[1][0], '2026-12-12 12:00:00');
      expect(rows[1][1], '');
      expect(rows[1][2], '支出');
      expect(rows[1][3], '42.50');
      expect(rows[1][4], '零钱');
    });

    test('rejects crafted sparse column references (DoS protection)', () {
      final bytes = _buildSyntheticXlsx(
        sharedStrings: const [],
        sheetXml:
            '<?xml version="1.0" encoding="UTF-8"?>'
            '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<sheetData>'
            '<row r="1">'
            '<c r="ZZZZZ1"><v>1</v></c>'
            '</row>'
            '</sheetData>'
            '</worksheet>',
      );
      expect(
        () => XlsxTableReader.readRows(bytes),
        throwsA(isA<XlsxFormatException>()),
      );
    });
  });
}
