import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Locally bundled Manrope typography. Sizes, weights and line heights are
/// the approved values from BRAND_GUIDELINES.md §4. The font is a variable
/// font, so each style sets the `wght` axis explicitly.
abstract final class AppTypography {
  static const String fontFamily = 'Manrope';

  static const TextStyle onboardingDisplay = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w800,
    height: 40 / 32,
    fontVariations: [FontVariation('wght', 800)],
  );

  static const TextStyle screenHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 36 / 28,
    fontVariations: [FontVariation('wght', 700)],
  );

  static const TextStyle sectionHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 28 / 22,
    fontVariations: [FontVariation('wght', 700)],
  );

  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 24 / 16,
    fontVariations: [FontVariation('wght', 600)],
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    fontVariations: [FontVariation('wght', 400)],
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 22 / 14,
    fontVariations: [FontVariation('wght', 400)],
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
    fontVariations: [FontVariation('wght', 600)],
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 18 / 12,
    fontVariations: [FontVariation('wght', 500)],
  );

  static const TextStyle metadata = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 18 / 12,
    fontVariations: [FontVariation('wght', 400)],
  );

  /// Wordmark: Manrope 800, exact casing ResiboBai.
  static const TextStyle wordmark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 32 / 24,
    fontVariations: [FontVariation('wght', 800)],
  );

  /// Tagline: Manrope 400, visually secondary.
  static const TextStyle tagline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 18 / 12,
    fontVariations: [FontVariation('wght', 400)],
  );

  static TextTheme textTheme(AppBrandColors colors) {
    TextStyle c(TextStyle s) => s.copyWith(color: colors.textPrimary);
    return TextTheme(
      displayLarge: c(onboardingDisplay),
      displayMedium: c(onboardingDisplay),
      displaySmall: c(screenHeading),
      headlineLarge: c(screenHeading),
      headlineMedium: c(screenHeading),
      headlineSmall: c(sectionHeading),
      titleLarge: c(sectionHeading),
      titleMedium: c(cardTitle),
      titleSmall: c(cardTitle),
      bodyLarge: c(bodyLarge),
      bodyMedium: c(body),
      bodySmall: c(metadata),
      labelLarge: c(button),
      labelMedium: c(label),
      labelSmall: c(metadata),
    );
  }
}
