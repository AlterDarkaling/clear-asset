import 'package:material_ui/material_ui.dart';

import '../../domain/models/asset_category.dart';
import '../../domain/models/valuation_models.dart';
import 'app_colors.dart';

/// Dynamic semantic color tokens injected via [ThemeExtension].
///
/// Centralizes macro asset category colors, surface/frosted hairline colors,
/// and user-selectable gain/loss colors (`greenUpRedDown` vs `redUpGreenDown`).
@immutable
class SemanticColors extends ThemeExtension<SemanticColors> {
  const SemanticColors({
    required this.positive,
    required this.negative,
    required this.liquid,
    required this.investment,
    required this.liability,
    required this.cardBackground,
    required this.cardBorder,
    required this.frostedFill,
    required this.frostedBorder,
  });

  /// Builds Light-mode semantic colors for [scheme].
  factory SemanticColors.light(GainLossColorScheme scheme) {
    final greenUp = scheme == GainLossColorScheme.greenUpRedDown;
    return SemanticColors(
      positive: greenUp ? AppColors.lightGreen : AppColors.lightRed,
      negative: greenUp ? AppColors.lightRed : AppColors.lightGreen,
      liquid: AppColors.lightLiquid,
      investment: AppColors.lightInvestment,
      liability: AppColors.lightLiability,
      cardBackground: AppColors.lightCardBackground,
      cardBorder: AppColors.lightCardBorder,
      frostedFill: AppColors.lightFrostedFill,
      frostedBorder: AppColors.lightFrostedBorder,
    );
  }

  /// Builds Dark-mode semantic colors for [scheme].
  factory SemanticColors.dark(GainLossColorScheme scheme) {
    final greenUp = scheme == GainLossColorScheme.greenUpRedDown;
    return SemanticColors(
      positive: greenUp ? AppColors.darkGreen : AppColors.darkRed,
      negative: greenUp ? AppColors.darkRed : AppColors.darkGreen,
      liquid: AppColors.darkLiquid,
      investment: AppColors.darkInvestment,
      liability: AppColors.darkLiability,
      cardBackground: AppColors.darkCardBackground,
      cardBorder: AppColors.darkCardBorder,
      frostedFill: AppColors.darkFrostedFill,
      frostedBorder: AppColors.darkFrostedBorder,
    );
  }

  final Color positive;
  final Color negative;
  final Color liquid;
  final Color investment;
  final Color liability;
  final Color cardBackground;
  final Color cardBorder;
  final Color frostedFill;
  final Color frostedBorder;

  /// Returns the macro semantic color for [category].
  Color forCategory(AssetCategory category) {
    switch (category) {
      case AssetCategory.liquid:
        return liquid;
      case AssetCategory.investment:
        return investment;
      case AssetCategory.liability:
        return liability;
    }
  }

  /// Resolves [SemanticColors] from [context], falling back gracefully to
  /// brightness defaults if [AppTheme] was not explicitly mounted.
  static SemanticColors of(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<SemanticColors>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark
        ? SemanticColors.dark(GainLossColorScheme.greenUpRedDown)
        : SemanticColors.light(GainLossColorScheme.greenUpRedDown);
  }

  @override
  SemanticColors copyWith({
    Color? positive,
    Color? negative,
    Color? liquid,
    Color? investment,
    Color? liability,
    Color? cardBackground,
    Color? cardBorder,
    Color? frostedFill,
    Color? frostedBorder,
  }) {
    return SemanticColors(
      positive: positive ?? this.positive,
      negative: negative ?? this.negative,
      liquid: liquid ?? this.liquid,
      investment: investment ?? this.investment,
      liability: liability ?? this.liability,
      cardBackground: cardBackground ?? this.cardBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      frostedFill: frostedFill ?? this.frostedFill,
      frostedBorder: frostedBorder ?? this.frostedBorder,
    );
  }

  @override
  SemanticColors lerp(ThemeExtension<SemanticColors>? other, double t) {
    if (other is! SemanticColors) return this;
    return SemanticColors(
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      liquid: Color.lerp(liquid, other.liquid, t)!,
      investment: Color.lerp(investment, other.investment, t)!,
      liability: Color.lerp(liability, other.liability, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      frostedFill: Color.lerp(frostedFill, other.frostedFill, t)!,
      frostedBorder: Color.lerp(frostedBorder, other.frostedBorder, t)!,
    );
  }
}
