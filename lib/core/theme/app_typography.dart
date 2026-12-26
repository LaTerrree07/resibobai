import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Locally bundled Manrope typography. The scale follows the Signature UI v2
/// hierarchy: home hero 32/700, page title 28/700, section heading 20/700,
/// card title 16/600, body 14/400 with 1.5 line height, button 14/600 and
/// metadata 12/500. Onboarding keeps the approved 32/800 display style. The
/// font is a variable font, so each style sets the `wght` axis explicitly.
abstract final class AppTypography {
  static const String fontFamily = 'Manrope';

  static const TextStyle onboardingDisplay = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w800,
    height: 40 / 32,
    fontVariations: [FontVariation('wght', 800)],
  );

  /// Home hero: 32 sp, weight 700, line height 1.15.
  static const TextStyle hero = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.15,
    fontVariations: [FontVariation('wght', 700)],
  );

  /// Page title: 28 sp, weight 700, line height 1.2.
  static const TextStyle screenHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
    fontVariations: [FontVariation('wght', 700)],
  );

  /// Section heading: 20 sp, weight 700, line height 1.3.
  static const TextStyle sectionHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.3,
    fontVariations: [FontVariation('wght', 700)],
  );

  /// Card title: 16 sp, weight 600, line height 1.35.
  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.35,
    fontVariations: [FontVariation('wght', 600)],
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    fontVariations: [FontVariation('wght', 400)],
  );

  /// Body: 14 sp, weight 400, line height 1.5.
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    fontVariations: [FontVariation('wght', 400)],
  );

  /// Button/label: 14 sp, weight 600, line height 1.35.
  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.35,
    fontVariations: [FontVariation('wght', 600)],
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
    fontVariations: [FontVariation('wght', 500)],
  );

  /// Metadata: 12 sp, weight 500, line height 1.4.
  static const TextStyle metadata = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
    fontVariations: [FontVariation('wght', 500)],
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
