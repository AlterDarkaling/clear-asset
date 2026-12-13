import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/semantic_colors.dart';

/// Restrained frosted-glass surface with backdrop blur and 1px hairline border.
///
/// Intended strictly for the floating navigation pill, sticky summary headers,
/// modal balance edit sheets, and chart crosshair tooltips.
class FrostedContainer extends StatelessWidget {
  const FrostedContainer({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.sigma = 18,
    this.padding,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double sigma;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final semantic = SemanticColors.of(context);

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: semantic.frostedFill,
            borderRadius: borderRadius,
            border: Border.all(
              color: semantic.frostedBorder,
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
