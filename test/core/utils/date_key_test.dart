import 'package:clear_asset/core/utils/date_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DateKey.format and DateKey.parse', () {
    test('formats and parses local DateTime without timezone shift', () {
      final dt = DateTime(2026, 3, 7, 23, 59, 59);
      expect(DateKey.format(dt), '2026-03-07');

      final utcInstant = DateTime(2026, 3, 7, 0, 5).toUtc();
      expect(DateKey.format(utcInstant), '2026-03-07');

      final parsed = DateKey.parse('2026-03-07');
      expect(parsed.isUtc, isFalse);
      expect(parsed, DateTime(2026, 3, 7));
    });

    test('today uses injected clock when provided', () {
      expect(DateKey.today(now: DateTime(2026, 12, 12, 0, 5)), '2026-12-12');
    });

    test('rejects malformed or impossible calendar dates', () {
      expect(() => DateKey.parse('2026-2-7'), throwsFormatException);
      expect(() => DateKey.parse('2026-02-29'), throwsFormatException);
      expect(() => DateKey.parse('2026-13-01'), throwsFormatException);
      expect(() => DateKey.parse('not-a-date'), throwsFormatException);
    });
  });

  group('DateKey.addDays', () {
    test('adds and subtracts days across month and year boundaries', () {
      expect(DateKey.addDays('2026-12-31', 1), '2027-01-01');
      expect(DateKey.addDays('2027-01-01', -1), '2026-12-31');
      expect(DateKey.addDays('2028-02-28', 1), '2028-02-29');
      expect(DateKey.addDays('2026-03-01', -1), '2026-02-28');
    });
  });

  group('DateKey.monthEnd', () {
    test('computes month end for non-leap, leap, and December', () {
      expect(DateKey.monthEnd(2026, 2), '2026-02-28');
      expect(DateKey.monthEnd(2028, 2), '2028-02-29');
      expect(DateKey.monthEnd(2026, 12), '2026-12-31');
      expect(DateKey.monthEnd(2026, 4), '2026-04-30');
    });

    test('rejects out-of-range month values', () {
      expect(() => DateKey.monthEnd(2026, 0), throwsRangeError);
      expect(() => DateKey.monthEnd(2026, 13), throwsRangeError);
    });
  });

  group('DateKey.shiftWeekendToFriday', () {
    test('shifts Saturday and Sunday to Friday and leaves weekdays unchanged', () {
      // 2026-12-12 is Saturday -> 2026-12-11 (Friday)
      expect(DateKey.shiftWeekendToFriday('2026-12-12'), '2026-12-11');
      // 2026-12-13 is Sunday -> 2026-12-11 (Friday)
      expect(DateKey.shiftWeekendToFriday('2026-12-13'), '2026-12-11');
      // 2026-12-10 is Thursday -> unchanged
      expect(DateKey.shiftWeekendToFriday('2026-12-10'), '2026-12-10');
      // 2027-05-01 is Saturday -> crosses month boundary to 2027-04-30 (Friday)
      expect(DateKey.shiftWeekendToFriday('2027-05-01'), '2027-04-30');
    });
  });

  group('DateKey.isAfter', () {
    test('compares two valid date keys chronologically', () {
      expect(DateKey.isAfter('2026-12-12', '2026-12-11'), isTrue);
      expect(DateKey.isAfter('2026-12-12', '2026-12-12'), isFalse);
      expect(DateKey.isAfter('2026-12-10', '2026-12-11'), isFalse);
      expect(DateKey.isAfter('2027-01-01', '2026-12-31'), isTrue);
    });
  });

  group('DateKey.daysBetween', () {
    test('computes signed calendar day difference across month, year, and leap boundaries', () {
      expect(DateKey.daysBetween('2026-12-09', '2027-01-09'), 31);
      expect(DateKey.daysBetween('2026-12-10', '2026-12-10'), 0);
      expect(DateKey.daysBetween('2026-12-10', '2026-12-09'), -1);
      expect(DateKey.daysBetween('2028-02-28', '2028-03-01'), 2);
      expect(DateKey.daysBetween('2026-02-28', '2026-03-01'), 1);
    });
  });

  group('DateKey.formatUtcTimestamp', () {
    test('always pads fractional seconds to 6 digits for lexicographical order', () {
      final t1 = DateTime.utc(2026, 12, 12, 10, 0, 0, 123, 0);
      final t2 = DateTime.utc(2026, 12, 12, 10, 0, 0, 123, 200);
      final s1 = DateKey.formatUtcTimestamp(t1);
      final s2 = DateKey.formatUtcTimestamp(t2);

      expect(s1, '2026-12-12T10:00:00.123000Z');
      expect(s2, '2026-12-12T10:00:00.123200Z');
      expect(s1.compareTo(s2), lessThan(0));
    });
  });
}
