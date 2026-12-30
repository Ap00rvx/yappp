import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Editorial typography pairing:
/// - **PlayfairDisplay** (Google Fonts, OFL) for expressive headings/titles.
/// - **PlusJakartaSans** (Google Fonts, OFL) as the crisp neo-grotesque UI sans
///   (drop-in open-source alternative to commercial *Saans*).
final class AppTypography {
  const AppTypography._();

  static const String displayFontFamily = 'PlayfairDisplay';
  static const String bodyFontFamily = 'PlusJakartaSans';

  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 36,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.8,
      height: 1.12,
      color: AppColors.textPrimary,
    ),
    displaySmall: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 29,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      height: 1.18,
      color: AppColors.textPrimary,
    ),
    headlineSmall: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 23,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
      height: 1.24,
      color: AppColors.textPrimary,
    ),
    titleLarge: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 21,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      height: 1.24,
      color: AppColors.textPrimary,
    ),
    titleMedium: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 17,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
      height: 1.28,
      color: AppColors.textPrimary,
    ),
    titleSmall: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.28,
      color: AppColors.textPrimary,
    ),
    bodyLarge: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: AppColors.textPrimary,
    ),
    bodyMedium: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.4,
      color: AppColors.textSecondary,
    ),
    labelLarge: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: AppColors.textPrimary,
    ),
    labelSmall: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.25,
      color: AppColors.textMuted,
    ),
  );
}
