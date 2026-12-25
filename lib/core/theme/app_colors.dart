import 'package:material_ui/material_ui.dart';

/// Quiet Precision visual design tokens for ClearAsset Light & Dark themes.
final class AppColors {
  const AppColors._();

  // Light mode surface & text tokens
  static const Color lightScaffoldBackground = Color(0xFFF3F5F8);
  static const Color lightCardBackground = Color(0xFFFFFFFF);
  static const Color lightCardBorder = Color(0x0F0F172A); // #0F172A @ 6%
  static const Color lightFrostedFill = Color(0xBDFFFFFF); // White @ 74%
  static const Color lightFrostedBorder = Color(0x140F172A); // #0F172A @ 8%
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightAccent = Color(0xFF0057CC);
  static const Color lightOutline = Color(0xFFCBD5E1);

  // Light mode macro category & gain/loss tokens (WCAG AA contrast compliant)
  static const Color lightLiquid = Color(0xFF1D4ED8);
  static const Color lightInvestment = Color(0xFF6D28D9);
  static const Color lightLiability = Color(0xFFBE123C);
  static const Color lightGreen = Color(0xFF047857);
  static const Color lightRed = Color(0xFFC81E1E);

  // Dark mode surface & text tokens
  static const Color darkScaffoldBackground = Color(0xFF0B0E14);
  static const Color darkCardBackground = Color(0xFF151A23);
  static const Color darkCardBorder = Color(0x12FFFFFF); // #FFFFFF @ 7%
  static const Color darkFrostedFill = Color(0xBD181E2A); // #181E2A @ 74%
  static const Color darkFrostedBorder = Color(0x1AFFFFFF); // #FFFFFF @ 10%
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkAccent = Color(0xFF60A5FA);
  static const Color darkOutline = Color(0xFF334155);

  // Dark mode macro category & gain/loss tokens
  static const Color darkLiquid = Color(0xFF60A5FA);
  static const Color darkInvestment = Color(0xFFA78BFA);
  static const Color darkLiability = Color(0xFFFB7185);
  static const Color darkGreen = Color(0xFF34D399);
  static const Color darkRed = Color(0xFFF87171);
}
