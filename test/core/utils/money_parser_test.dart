import 'package:clear_asset/core/utils/money_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoneyParser.tryParseToCents', () {
    test('parses valid inputs to exact integer cents without float drift', () {
      expect(MoneyParser.tryParseToCents('0'), 0);
      expect(MoneyParser.tryParseToCents('0.1'), 10);
      expect(MoneyParser.tryParseToCents('496.96'), 49696);
      expect(MoneyParser.tryParseToCents(' 1,234.50 '), 123450);
      expect(MoneyParser.tryParseToCents('999999999.99'), 99999999999);
    });

    test('parses additional boundary valid values accurately', () {
      expect(MoneyParser.tryParseToCents('0.00'), 0);
      expect(MoneyParser.tryParseToCents('0.05'), 5);
      expect(MoneyParser.tryParseToCents('19.99'), 1999);
      expect(MoneyParser.tryParseToCents('1,000,000'), 100000000);
    });

    test('rejects invalid, negative, or >2 decimal inputs', () {
      expect(MoneyParser.tryParseToCents(''), isNull);
      expect(MoneyParser.tryParseToCents('   '), isNull);
      expect(MoneyParser.tryParseToCents('-50'), isNull);
      expect(MoneyParser.tryParseToCents('-0.01'), isNull);
      expect(MoneyParser.tryParseToCents('+50'), isNull);
      expect(MoneyParser.tryParseToCents('12.345'), isNull);
      expect(MoneyParser.tryParseToCents('abc'), isNull);
      expect(MoneyParser.tryParseToCents('12..3'), isNull);
      expect(MoneyParser.tryParseToCents('12.'), isNull);
      expect(MoneyParser.tryParseToCents('.5'), isNull);
      expect(MoneyParser.tryParseToCents('.'), isNull);
      expect(MoneyParser.tryParseToCents('99999999999999999999'), isNull);
    });
  });

  group('MoneyParser.formatCents', () {
    test('formats cents with thousands separator and optional sign', () {
      expect(MoneyParser.formatCents(4268050), '¥42,680.50');
      expect(MoneyParser.formatCents(-200000), '-¥2,000.00');
      expect(MoneyParser.formatCents(184020, showPlusSign: true), '+¥1,840.20');
    });

    test('handles zero, sub-yuan, and showSymbol flag correctly', () {
      expect(MoneyParser.formatCents(0), '¥0.00');
      expect(MoneyParser.formatCents(0, showPlusSign: true), '¥0.00');
      expect(MoneyParser.formatCents(5), '¥0.05');
      expect(MoneyParser.formatCents(-5), '-¥0.05');
      expect(MoneyParser.formatCents(-200005), '-¥2,000.05');
      expect(MoneyParser.formatCents(4268050, showSymbol: false), '42,680.50');
      expect(MoneyParser.formatCents(-200000, showSymbol: false), '-2,000.00');
      expect(
        MoneyParser.formatCents(184020, showSymbol: false, showPlusSign: true),
        '+1,840.20',
      );
    });
  });
}
