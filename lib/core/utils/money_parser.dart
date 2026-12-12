/// Pure integer-cent currency parsing and CNY formatting utilities.
///
/// Strictly avoids floating-point arithmetic so decimal inputs never suffer
/// IEEE-754 drift (e.g., `496.96 * 100`).
final class MoneyParser {
  const MoneyParser._();

  static const int _maxInt64 = 0x7fffffffffffffff;
  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _whitespace = RegExp(r'\s+');

  /// Parses a non-negative decimal currency string into exact integer cents.
  ///
  /// Strips commas and whitespace, splits on `.`, validates up to 2 fractional
  /// digits, and computes `yuan * 100 + fen` purely in integer math.
  /// Returns `null` for empty, negative, malformed, >2-decimal, or overflowing
  /// inputs.
  static int? tryParseToCents(String raw) {
    final cleaned = raw.replaceAll(',', '').replaceAll(_whitespace, '');
    if (cleaned.isEmpty) return null;

    final parts = cleaned.split('.');
    if (parts.length > 2) return null;

    final yuanPart = parts[0];
    if (!_digitsOnly.hasMatch(yuanPart)) return null;

    final yuan = int.tryParse(yuanPart);
    if (yuan == null) return null;

    var fen = 0;
    if (parts.length == 2) {
      final fenPart = parts[1];
      if (fenPart.isEmpty ||
          fenPart.length > 2 ||
          !_digitsOnly.hasMatch(fenPart)) {
        return null;
      }
      fen = fenPart.length == 1
          ? int.parse(fenPart) * 10
          : int.parse(fenPart);
    }

    if (yuan > (_maxInt64 - fen) ~/ 100) return null;
    return yuan * 100 + fen;
  }

  /// Formats integer [cents] as a CNY string with thousands separators and
  /// exactly 2 decimal places (e.g., `¥42,680.50`, `-¥2,000.00`, `+¥1,840.20`).
  static String formatCents(
    int cents, {
    bool showSymbol = true,
    bool showPlusSign = false,
  }) {
    final isNegative = cents < 0;
    final yuan = (cents ~/ 100).abs();
    final fen = cents.remainder(100).abs();

    final sign = isNegative
        ? '-'
        : (showPlusSign && cents > 0 ? '+' : '');
    final symbol = showSymbol ? '¥' : '';
    final formattedYuan = _formatThousands(yuan.toString());
    final formattedFen = fen.toString().padLeft(2, '0');

    return '$sign$symbol$formattedYuan.$formattedFen';
  }

  static String _formatThousands(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final firstGroupLength = digits.length % 3;
    if (firstGroupLength != 0) {
      buffer.write(digits.substring(0, firstGroupLength));
    }
    for (var i = firstGroupLength; i < digits.length; i += 3) {
      if (buffer.isNotEmpty) buffer.write(',');
      buffer.write(digits.substring(i, i + 3));
    }
    return buffer.toString();
  }
}
