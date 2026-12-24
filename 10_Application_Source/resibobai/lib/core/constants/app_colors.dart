import 'package:flutter/material.dart';

/// Approved color tokens from `02_Branding_and_Assets/color-tokens.json`
/// and BRAND_GUIDELINES.md v1.1. Do not change these values without owner
/// approval.
abstract final class AppColors {
  // Brand artwork colors.
  static const Color brandViolet = Color(0xFF7964ED);
  static const Color brandDeepSpace = Color(0xFF19182B);
  static const Color brandCyan = Color(0xFF9EF1EF);
  static const Color brandLavender = Color(0xFFAB9DFF);
  static const Color brandCloudWhite = Color(0xFFF8F7FC);
  static const Color brandDeepViolet = Color(0xFF5943CC);

  // Light scheme tokens.
  static const Color lightBackground = Color(0xFFF8F7FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF0EDF7);
  static const Color lightPrimary = Color(0xFF5943CC);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFEAE5FF);
  static const Color lightOnPrimaryContainer = Color(0xFF242239);
  static const Color lightTextPrimary = Color(0xFF242239);
  static const Color lightTextSecondary = Color(0xFF625F76);
  static const Color lightDivider = Color(0xFFDDD9E9);
  static const Color lightControlOutline = Color(0xFF827D99);
  static const Color lightIntelligenceContainer = Color(0xFF9EF1EF);
  static const Color lightOnIntelligenceContainer = Color(0xFF19182B);
  static const Color lightSuccess = Color(0xFF267348);
  static const Color lightWarning = Color(0xFF8A590A);
  static const Color lightError = Color(0xFFB3261E);
  static const Color lightInformation = Color(0xFF245F9E);

  // Dark scheme tokens.
  static const Color darkBackground = Color(0xFF12111E);
  static const Color darkSurface = Color(0xFF201F31);
  static const Color darkSurfaceVariant = Color(0xFF29273C);
  static const Color darkPrimary = Color(0xFFAB9DFF);
  static const Color darkOnPrimary = Color(0xFF19182B);
  static const Color darkPrimaryContainer = Color(0xFF30294F);
  static const Color darkOnPrimaryContainer = Color(0xFFF0EDF9);
  static const Color darkTextPrimary = Color(0xFFF0EDF9);
  static const Color darkTextSecondary = Color(0xFFB8B5CC);
  static const Color darkDivider = Color(0xFF37354A);
  static const Color darkControlOutline = Color(0xFF77748B);
  static const Color darkIntelligenceContainer = Color(0xFF9EF1EF);
  static const Color darkOnIntelligenceContainer = Color(0xFF19182B);
  static const Color darkSuccess = Color(0xFF85D5A1);
  static const Color darkWarning = Color(0xFFF4C66B);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkInformation = Color(0xFF9CCBFF);

  /// Semantic brand colors that are not part of Material's baseline
  /// [ColorScheme], supplied through [AppBrandColors] theme extension.
  static AppBrandColors lightBrand = const AppBrandColors(
    textPrimary: lightTextPrimary,
    textSecondary: lightTextSecondary,
    divider: lightDivider,
    controlOutline: lightControlOutline,
    intelligenceContainer: lightIntelligenceContainer,
    onIntelligenceContainer: lightOnIntelligenceContainer,
    success: lightSuccess,
    warning: lightWarning,
    error: lightError,
    information: lightInformation,
    brandViolet: brandViolet,
    brandCyan: brandCyan,
    brandDeepSpace: brandDeepSpace,
    brandLavender: brandLavender,
    brandDeepViolet: brandDeepViolet,
    brandCloudWhite: brandCloudWhite,
  );

  static AppBrandColors darkBrand = const AppBrandColors(
    textPrimary: darkTextPrimary,
    textSecondary: darkTextSecondary,
    divider: darkDivider,
    controlOutline: darkControlOutline,
    intelligenceContainer: darkIntelligenceContainer,
    onIntelligenceContainer: darkOnIntelligenceContainer,
    success: darkSuccess,
    warning: darkWarning,
    error: darkError,
    information: darkInformation,
    brandViolet: brandViolet,
    brandCyan: brandCyan,
    brandDeepSpace: brandDeepSpace,
    brandLavender: brandLavender,
    brandDeepViolet: brandDeepViolet,
    brandCloudWhite: brandCloudWhite,
  );

  static ColorScheme lightScheme() {
    final ColorScheme base = ColorScheme.fromSeed(
      seedColor: lightPrimary,
      brightness: Brightness.light,
    );
    return base.copyWith(
      primary: lightPrimary,
      onPrimary: lightOnPrimary,
      primaryContainer: lightPrimaryContainer,
      onPrimaryContainer: lightOnPrimaryContainer,
      secondary: lightPrimary,
      onSecondary: lightOnPrimary,
      secondaryContainer: lightPrimaryContainer,
      onSecondaryContainer: lightOnPrimaryContainer,
      tertiary: lightIntelligenceContainer,
      onTertiary: lightOnIntelligenceContainer,
      error: lightError,
      onError: Colors.white,
      surface: lightBackground,
      onSurface: lightTextPrimary,
      onSurfaceVariant: lightTextSecondary,
      outline: lightControlOutline,
      outlineVariant: lightDivider,
      surfaceContainerLowest: lightSurface,
      surfaceContainerLow: lightSurface,
      surfaceContainer: lightSurface,
      surfaceContainerHigh: lightSurfaceVariant,
      surfaceContainerHighest: lightSurfaceVariant,
      inverseSurface: brandDeepSpace,
      onInverseSurface: Colors.white,
      inversePrimary: lightPrimaryContainer,
      surfaceTint: Colors.transparent,
    );
  }

  static ColorScheme darkScheme() {
    final ColorScheme base = ColorScheme.fromSeed(
      seedColor: darkPrimary,
      brightness: Brightness.dark,
    );
    return base.copyWith(
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: darkOnPrimaryContainer,
      secondary: darkPrimary,
      onSecondary: darkOnPrimary,
      secondaryContainer: darkPrimaryContainer,
      onSecondaryContainer: darkOnPrimaryContainer,
      tertiary: darkIntelligenceContainer,
      onTertiary: darkOnIntelligenceContainer,
      error: darkError,
      onError: brandDeepSpace,
      surface: darkBackground,
      onSurface: darkTextPrimary,
      onSurfaceVariant: darkTextSecondary,
      outline: darkControlOutline,
      outlineVariant: darkDivider,
      surfaceContainerLowest: darkBackground,
      surfaceContainerLow: darkSurface,
      surfaceContainer: darkSurface,
      surfaceContainerHigh: darkSurfaceVariant,
      surfaceContainerHighest: darkSurfaceVariant,
      inverseSurface: lightSurface,
      onInverseSurface: brandDeepSpace,
      inversePrimary: darkPrimaryContainer,
      surfaceTint: Colors.transparent,
    );
  }
}

/// Theme extension with the approved semantic tokens that Material's
/// [ColorScheme] does not model directly.
@immutable
class AppBrandColors extends ThemeExtension<AppBrandColors> {
  const AppBrandColors({
    required this.textPrimary,
    required this.textSecondary,
    required this.divider,
    required this.controlOutline,
    required this.intelligenceContainer,
    required this.onIntelligenceContainer,
    required this.success,
    required this.warning,
    required this.error,
    required this.information,
    required this.brandViolet,
    required this.brandCyan,
    required this.brandDeepSpace,
    required this.brandLavender,
    required this.brandDeepViolet,
    required this.brandCloudWhite,
  });

  final Color textPrimary;
  final Color textSecondary;
  final Color divider;
  final Color controlOutline;
  final Color intelligenceContainer;
  final Color onIntelligenceContainer;
  final Color success;
  final Color warning;
  final Color error;
  final Color information;
  final Color brandViolet;
  final Color brandCyan;
  final Color brandDeepSpace;
  final Color brandLavender;
  final Color brandDeepViolet;
  final Color brandCloudWhite;

  static AppBrandColors of(BuildContext context) =>
      Theme.of(context).extension<AppBrandColors>() ??
      AppColors.lightBrand;

  @override
  AppBrandColors copyWith({
    Color? textPrimary,
    Color? textSecondary,
    Color? divider,
    Color? controlOutline,
    Color? intelligenceContainer,
    Color? onIntelligenceContainer,
    Color? success,
    Color? warning,
    Color? error,
    Color? information,
    Color? brandViolet,
    Color? brandCyan,
    Color? brandDeepSpace,
    Color? brandLavender,
    Color? brandDeepViolet,
    Color? brandCloudWhite,
  }) {
    return AppBrandColors(
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      divider: divider ?? this.divider,
      controlOutline: controlOutline ?? this.controlOutline,
      intelligenceContainer:
          intelligenceContainer ?? this.intelligenceContainer,
      onIntelligenceContainer:
          onIntelligenceContainer ?? this.onIntelligenceContainer,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      information: information ?? this.information,
      brandViolet: brandViolet ?? this.brandViolet,
      brandCyan: brandCyan ?? this.brandCyan,
      brandDeepSpace: brandDeepSpace ?? this.brandDeepSpace,
      brandLavender: brandLavender ?? this.brandLavender,
      brandDeepViolet: brandDeepViolet ?? this.brandDeepViolet,
      brandCloudWhite: brandCloudWhite ?? this.brandCloudWhite,
    );
  }

  @override
  AppBrandColors lerp(ThemeExtension<AppBrandColors>? other, double t) {
    if (other is! AppBrandColors) {
      return this;
    }
    return AppBrandColors(
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      controlOutline: Color.lerp(controlOutline, other.controlOutline, t)!,
      intelligenceContainer: Color.lerp(
        intelligenceContainer,
        other.intelligenceContainer,
        t,
      )!,
      onIntelligenceContainer: Color.lerp(
        onIntelligenceContainer,
        other.onIntelligenceContainer,
        t,
      )!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      information: Color.lerp(information, other.information, t)!,
      brandViolet: Color.lerp(brandViolet, other.brandViolet, t)!,
      brandCyan: Color.lerp(brandCyan, other.brandCyan, t)!,
      brandDeepSpace: Color.lerp(brandDeepSpace, other.brandDeepSpace, t)!,
      brandLavender: Color.lerp(brandLavender, other.brandLavender, t)!,
      brandDeepViolet: Color.lerp(brandDeepViolet, other.brandDeepViolet, t)!,
      brandCloudWhite: Color.lerp(brandCloudWhite, other.brandCloudWhite, t)!,
    );
  }
}
