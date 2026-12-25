import 'package:material_ui/material_ui.dart';

import '../../domain/models/valuation_models.dart';
import 'app_colors.dart';
import 'semantic_colors.dart';

/// Builds Light and Dark [ThemeData] following the Quiet Precision aesthetic.
final class AppTheme {
  const AppTheme._();

  /// Light theme configured with `#F3F5F8` canvas, `#FFFFFF` cards, and [scheme].
  static ThemeData light(GainLossColorScheme scheme) {
    return _buildTheme(
      brightness: Brightness.light,
      scaffoldBackground: AppColors.lightScaffoldBackground,
      cardBackground: AppColors.lightCardBackground,
      cardBorder: AppColors.lightCardBorder,
      textPrimary: AppColors.lightTextPrimary,
      textSecondary: AppColors.lightTextSecondary,
      accent: AppColors.lightAccent,
      error: AppColors.lightRed,
      semantic: SemanticColors.light(scheme),
    );
  }

  /// Dark theme configured with `#0B0E14` canvas, `#151A23` cards, and [scheme].
  static ThemeData dark(GainLossColorScheme scheme) {
    return _buildTheme(
      brightness: Brightness.dark,
      scaffoldBackground: AppColors.darkScaffoldBackground,
      cardBackground: AppColors.darkCardBackground,
      cardBorder: AppColors.darkCardBorder,
      textPrimary: AppColors.darkTextPrimary,
      textSecondary: AppColors.darkTextSecondary,
      accent: AppColors.darkAccent,
      error: AppColors.darkRed,
      semantic: SemanticColors.dark(scheme),
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required Color scaffoldBackground,
    required Color cardBackground,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSecondary,
    required Color accent,
    required Color error,
    required SemanticColors semantic,
  }) {
    final isDark = brightness == Brightness.dark;
    final baseColorScheme = isDark
        ? const ColorScheme.dark()
        : const ColorScheme.light();

    final onAccent = isDark ? AppColors.darkScaffoldBackground : Colors.white;
    final onErrorColor =
        isDark ? AppColors.darkScaffoldBackground : Colors.white;
    final inputOutline =
        isDark ? AppColors.darkOutline : AppColors.lightOutline;

    final colorScheme = baseColorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accent.withValues(alpha: 0.14),
      onPrimaryContainer: accent,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: accent.withValues(alpha: 0.14),
      onSecondaryContainer: accent,
      surface: cardBackground,
      surfaceContainerHigh: cardBackground,
      surfaceContainerHighest: scaffoldBackground,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: inputOutline,
      outlineVariant: cardBorder,
      error: error,
      onError: onErrorColor,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      cardColor: cardBackground,
      dividerColor: cardBorder,
      cardTheme: CardThemeData(
        color: cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: cardBorder, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: cardBorder,
        thickness: 1,
        space: 1,
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: textPrimary,
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
        ),
        titleLarge: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w400,
        ),
        bodyMedium: TextStyle(
          color: textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        bodySmall: TextStyle(
          color: textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ),
        labelMedium: TextStyle(
          color: textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[semantic],
    );
  }
}
