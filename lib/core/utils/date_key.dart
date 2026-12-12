/// Utilities for local calendar date keys in `YYYY-MM-DD` format.
///
/// Always constructs local [DateTime] instances (`DateTime(y, m, d)`) to avoid
/// UTC truncation off-by-one bugs across timezones and DST transitions.
final class DateKey {
  const DateKey._();

  static final RegExp _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Formats [dt] using its local calendar year, month, and day components.
  ///
  /// Converts UTC [DateTime] values to local time first so callers cannot hit
  /// timezone off-by-one bugs.
  static String format(DateTime dt) {
    final local = dt.isUtc ? dt.toLocal() : dt;
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Parses a strict `YYYY-MM-DD` [key] into a local midnight [DateTime].
  ///
  /// Throws a [FormatException] if [key] is malformed or represents a
  /// non-existent calendar date (such as `2026-02-29`).
  static DateTime parse(String key) {
    final match = _pattern.firstMatch(key);
    if (match == null) {
      throw FormatException('Invalid date key format: "$key"', key);
    }

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final dt = DateTime(year, month, day);

    if (dt.year != year || dt.month != month || dt.day != day) {
      throw FormatException('Invalid calendar date: "$key"', key);
    }

    return dt;
  }

  /// Returns today's local date key, or formats [now] when injected for tests.
  static String today({DateTime? now}) => format(now ?? DateTime.now());

  /// Adds [days] calendar days (positive or negative) to [key].
  static String addDays(String key, int days) {
    final dt = parse(key);
    return format(DateTime(dt.year, dt.month, dt.day + days));
  }

  /// Returns the last calendar day of [year]-[month] (1..12).
  static String monthEnd(int year, int month) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    return format(DateTime(year, month + 1, 0));
  }

  /// Shifts Saturday (-1 day) or Sunday (-2 days) back to Friday.
  ///
  /// Monday through Friday are returned unchanged.
  static String shiftWeekendToFriday(String key) {
    final dt = parse(key);
    return switch (dt.weekday) {
      DateTime.saturday => format(DateTime(dt.year, dt.month, dt.day - 1)),
      DateTime.sunday => format(DateTime(dt.year, dt.month, dt.day - 2)),
      _ => format(dt),
    };
  }

  /// Returns `true` if date key [a] is strictly chronologically after [b].
  static bool isAfter(String a, String b) => parse(a).isAfter(parse(b));

  /// Returns the signed number of calendar days from [startKey] to [endKey]
  /// (`endKey - startKey`), using UTC midnight to stay immune to DST transitions.
  static int daysBetween(String startKey, String endKey) {
    final start = parse(startKey);
    final end = parse(endKey);
    final startUtc = DateTime.utc(start.year, start.month, start.day);
    final endUtc = DateTime.utc(end.year, end.month, end.day);
    return endUtc.difference(startUtc).inDays;
  }

  /// Formats [dt] as a fixed-width UTC ISO-8601 timestamp with 6 fractional
  /// second digits (`YYYY-MM-DDTHH:MM:SS.mmmmmmZ`) so SQLite lexicographical
  /// ordering always matches chronological ordering.
  static String formatUtcTimestamp(DateTime dt) {
    final utc = dt.toUtc();
    final year = utc.year.toString().padLeft(4, '0');
    final month = utc.month.toString().padLeft(2, '0');
    final day = utc.day.toString().padLeft(2, '0');
    final hour = utc.hour.toString().padLeft(2, '0');
    final minute = utc.minute.toString().padLeft(2, '0');
    final second = utc.second.toString().padLeft(2, '0');
    final micros = (utc.millisecond * 1000 + utc.microsecond)
        .toString()
        .padLeft(6, '0');
    return '$year-$month-${day}T$hour:$minute:$second.${micros}Z';
  }
}
