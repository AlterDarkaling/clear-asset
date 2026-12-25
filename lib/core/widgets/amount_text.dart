import 'package:material_ui/material_ui.dart';

import '../utils/money_parser.dart';

/// Displays an integer-cent monetary amount using tabular figures (`tnum`).
///
/// When [masked] is `true`, renders `'••••••'` while preserving tabular
/// metrics so toggling privacy mode never causes horizontal layout jitter.
class AmountText extends StatelessWidget {
  const AmountText(
    this.cents, {
    super.key,
    required this.masked,
    this.style,
    this.showSymbol = true,
    this.showPlusSign = false,
  });

  final int cents;
  final bool masked;
  final TextStyle? style;
  final bool showSymbol;
  final bool showPlusSign;

  static const String maskedPlaceholder = '••••••';

  @override
  Widget build(BuildContext context) {
    final existingFeatures = style?.fontFeatures ?? const <FontFeature>[];
    final hasTabular =
        existingFeatures.contains(const FontFeature.tabularFigures());
    final resolvedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: hasTabular
          ? existingFeatures
          : <FontFeature>[
              ...existingFeatures,
              const FontFeature.tabularFigures(),
            ],
    );

    final text = masked
        ? maskedPlaceholder
        : MoneyParser.formatCents(
            cents,
            showSymbol: showSymbol,
            showPlusSign: showPlusSign,
          );

    return Text(
      text,
      style: resolvedStyle,
      semanticsLabel: masked ? '金额已隐藏' : null,
    );
  }
}
