import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_colors.dart';
import 'package:resibobai/core/theme/app_dimens.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/theme/app_typography.dart';
import 'package:resibobai/ui/core/widgets/resibobai_wordmark.dart';

import 'support/test_app.dart';

double _contrast(Color a, Color b) {
  double luminance(Color c) {
    double channel(double v) {
      return v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  final double la = luminance(a);
  final double lb = luminance(b);
  final double lighter = la > lb ? la : lb;
  final double darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('Approved color tokens', () {
    test('match 02_Branding_and_Assets/color-tokens.json', () {
      final File file = File('../../02_Branding_and_Assets/color-tokens.json');
      expect(file.existsSync(), isTrue,
          reason: 'token file must be in repo root for this check');
      final Map<String, dynamic> tokens =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      Color parse(Object? hex) => Color(
            0xFF000000 |
                int.parse((hex as String).replaceFirst('#', ''), radix: 16),
          );

      final Map<String, dynamic> light = tokens['light'] as Map<String, dynamic>;
      expect(AppColors.lightBackground, parse(light['background']));
      expect(AppColors.lightSurface, parse(light['surface']));
      expect(AppColors.lightSurfaceVariant, parse(light['surface_variant']));
      expect(AppColors.lightPrimary, parse(light['primary']));
      expect(AppColors.lightOnPrimary, parse(light['on_primary']));
      expect(AppColors.lightPrimaryContainer, parse(light['primary_container']));
      expect(
        AppColors.lightOnPrimaryContainer,
        parse(light['on_primary_container']),
      );
      expect(AppColors.lightTextPrimary, parse(light['text_primary']));
      expect(AppColors.lightTextSecondary, parse(light['text_secondary']));
      expect(AppColors.lightDivider, parse(light['divider']));
      expect(AppColors.lightControlOutline, parse(light['control_outline']));
      expect(
        AppColors.lightIntelligenceContainer,
        parse(light['intelligence_container']),
      );
      expect(
        AppColors.lightOnIntelligenceContainer,
        parse(light['on_intelligence_container']),
      );
      expect(AppColors.lightSuccess, parse(light['success']));
      expect(AppColors.lightWarning, parse(light['warning']));
      expect(AppColors.lightError, parse(light['error']));
      expect(AppColors.lightInformation, parse(light['information']));

      final Map<String, dynamic> dark = tokens['dark'] as Map<String, dynamic>;
      expect(AppColors.darkBackground, parse(dark['background']));
      expect(AppColors.darkSurface, parse(dark['surface']));
      expect(AppColors.darkSurfaceVariant, parse(dark['surface_variant']));
      expect(AppColors.darkPrimary, parse(dark['primary']));
      expect(AppColors.darkOnPrimary, parse(dark['on_primary']));
      expect(AppColors.darkPrimaryContainer, parse(dark['primary_container']));
      expect(
        AppColors.darkOnPrimaryContainer,
        parse(dark['on_primary_container']),
      );
      expect(AppColors.darkTextPrimary, parse(dark['text_primary']));
      expect(AppColors.darkTextSecondary, parse(dark['text_secondary']));
      expect(AppColors.darkDivider, parse(dark['divider']));
      expect(AppColors.darkControlOutline, parse(dark['control_outline']));
      expect(
        AppColors.darkIntelligenceContainer,
        parse(dark['intelligence_container']),
      );
      expect(
        AppColors.darkOnIntelligenceContainer,
        parse(dark['on_intelligence_container']),
      );
      expect(AppColors.darkSuccess, parse(dark['success']));
      expect(AppColors.darkWarning, parse(dark['warning']));
      expect(AppColors.darkError, parse(dark['error']));
      expect(AppColors.darkInformation, parse(dark['information']));

      final Map<String, dynamic> brand = tokens['brand'] as Map<String, dynamic>;
      expect(AppColors.brandViolet, parse(brand['violet']));
      expect(AppColors.brandDeepSpace, parse(brand['deep_space']));
      expect(AppColors.brandCyan, parse(brand['cyan']));
      expect(AppColors.brandLavender, parse(brand['lavender']));
      expect(AppColors.brandCloudWhite, parse(brand['cloud_white']));
      expect(AppColors.brandDeepViolet, parse(brand['deep_violet']));
    });

    test('key contrast ratios meet guidelines', () {
      expect(_contrast(AppColors.lightOnPrimary, AppColors.lightPrimary),
          closeTo(6.78, 0.1));
      expect(_contrast(AppColors.darkOnPrimary, AppColors.darkPrimary),
          closeTo(7.46, 0.1));
      expect(_contrast(AppColors.lightTextPrimary, AppColors.lightBackground),
          closeTo(14.46, 0.1));
      expect(
        _contrast(AppColors.lightTextSecondary, AppColors.lightBackground),
        closeTo(5.76, 0.1),
      );
      expect(_contrast(AppColors.darkTextPrimary, AppColors.darkBackground),
          closeTo(16.17, 0.1));
      expect(_contrast(AppColors.darkTextSecondary, AppColors.darkBackground),
          closeTo(9.35, 0.1));
      expect(
        _contrast(AppColors.brandDeepSpace, AppColors.brandCyan),
        closeTo(13.49, 0.1),
      );
      // Normal text pairs must reach WCAG AA 4.5:1.
      expect(_contrast(AppColors.lightTextPrimary, AppColors.lightSurface),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppColors.darkTextPrimary, AppColors.darkSurface),
          greaterThanOrEqualTo(4.5));
      // Non-text control outlines must reach 3:1.
      expect(_contrast(AppColors.lightControlOutline, AppColors.lightSurface),
          greaterThanOrEqualTo(3.0));
      expect(_contrast(AppColors.darkControlOutline, AppColors.darkSurface),
          greaterThanOrEqualTo(3.0));
      // Signature violet is not a white-text button surface.
      expect(_contrast(Colors.white, AppColors.brandViolet), lessThan(4.5));
    });
  });

  group('Material 3 themes', () {
    test('light theme exposes approved scheme and tokens', () {
      final ThemeData theme = AppTheme.light();
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.primary, AppColors.lightPrimary);
      expect(theme.colorScheme.surface, AppColors.lightBackground);
      expect(theme.scaffoldBackgroundColor, AppColors.lightBackground);
      final AppBrandColors brand = theme.extension<AppBrandColors>()!;
      expect(brand.textPrimary, AppColors.lightTextPrimary);
      expect(brand.intelligenceContainer, AppColors.brandCyan);
      expect(brand.onIntelligenceContainer, AppColors.brandDeepSpace);
    });

    test('dark theme exposes approved scheme and tokens', () {
      final ThemeData theme = AppTheme.dark();
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.primary, AppColors.darkPrimary);
      expect(theme.colorScheme.onPrimary, AppColors.darkOnPrimary);
      expect(theme.colorScheme.surface, AppColors.darkBackground);
      expect(theme.scaffoldBackgroundColor, AppColors.darkBackground);
      final AppBrandColors brand = theme.extension<AppBrandColors>()!;
      expect(brand.textPrimary, AppColors.darkTextPrimary);
      expect(brand.success, AppColors.darkSuccess);
    });

    test('typography uses Manrope with approved sizes, weights and heights', () {
      final TextTheme text = AppTheme.light().textTheme;
      expect(text.displayLarge!.fontFamily, 'Manrope');
      expect(text.displayLarge!.fontSize, 32);
      expect(text.displayLarge!.fontWeight, FontWeight.w800);
      expect(text.displayLarge!.height, closeTo(40 / 32, 0.001));
      expect(text.headlineLarge!.fontSize, 28);
      expect(text.headlineLarge!.fontWeight, FontWeight.w700);
      expect(text.headlineLarge!.height, closeTo(1.2, 0.001));
      // Signature UI v2 section heading: 20 sp, weight 700, line height 1.3.
      expect(text.headlineSmall!.fontSize, 20);
      expect(text.headlineSmall!.fontWeight, FontWeight.w700);
      expect(text.headlineSmall!.height, closeTo(1.3, 0.001));
      expect(text.titleMedium!.fontSize, 16);
      expect(text.titleMedium!.fontWeight, FontWeight.w600);
      expect(text.titleMedium!.height, closeTo(1.35, 0.001));
      expect(text.bodyLarge!.fontSize, 16);
      expect(text.bodyLarge!.fontWeight, FontWeight.w400);
      expect(text.bodyMedium!.fontSize, 14);
      expect(text.bodyMedium!.height, closeTo(1.5, 0.001));
      expect(text.labelLarge!.fontSize, 14);
      expect(text.labelLarge!.fontWeight, FontWeight.w600);
      expect(text.labelMedium!.fontSize, 12);
      expect(text.labelMedium!.fontWeight, FontWeight.w500);
      expect(text.bodySmall!.fontSize, 12);
      expect(text.bodySmall!.fontWeight, FontWeight.w500);
      expect(AppTypography.hero.fontSize, 32);
      expect(AppTypography.hero.fontWeight, FontWeight.w700);
      expect(AppTypography.hero.height, closeTo(1.15, 0.001));
      expect(
        text.displayLarge!.fontVariations,
        contains(const FontVariation('wght', 800)),
      );
      expect(AppTypography.wordmark.fontWeight, FontWeight.w800);
      expect(AppTypography.tagline.fontWeight, FontWeight.w400);
    });

    test('approved spacing, radius and size tokens', () {
      expect(AppSpacing.grid, 4);
      expect(AppSpacing.screenPaddingMin, 16);
      expect(AppSpacing.screenPaddingMax, 24);
      expect(AppSpacing.cardPadding, 16);
      expect(AppSpacing.cardGap, 12);
      expect(AppRadius.xs, 8);
      expect(AppRadius.sm, 12);
      expect(AppRadius.md, 16);
      expect(AppRadius.lg, 24);
      expect(AppSizes.minTouchTarget, 48);
      expect(AppSizes.buttonMinHeight, 48);
      expect(AppSizes.buttonMaxHeight, 52);
      expect(AppSizes.icon, 24);
    });
  });

  group('Theme mode support', () {
    testWidgets('renders light, dark and system themes', (tester) async {
      final light = await buildTestDependencies(themeMode: ThemeMode.light);
      await tester.pumpWidget(ResiboBaiApp(key: const ValueKey('light'), dependencies: light));
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.light);

      final dark = await buildTestDependencies(themeMode: ThemeMode.dark);
      await tester.pumpWidget(ResiboBaiApp(key: const ValueKey('dark'), dependencies: dark));
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final system = await buildTestDependencies(themeMode: ThemeMode.system);
      await tester.pumpWidget(ResiboBaiApp(key: const ValueKey('system'), dependencies: system));
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.dark);
    });
  });

  group('Wordmark', () {
    testWidgets('renders Resibo in text color and Bai in primary color', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: ResiboBaiWordmark(showTagline: true)),
        ),
      );
      final RichText rich = tester.widget(find.byType(RichText).first);
      final List<TextSpan> spans = <TextSpan>[];
      void collect(InlineSpan span) {
        if (span is TextSpan) {
          if (span.text != null) spans.add(span);
          for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
            collect(child);
          }
        }
      }
      collect(rich.text);
      final TextSpan resibo = spans.firstWhere((s) => s.text == 'Resibo');
      final TextSpan bai = spans.firstWhere((s) => s.text == 'Bai');
      expect(resibo.style!.color, AppColors.lightTextPrimary);
      expect(bai.style!.color, AppColors.lightPrimary);
      expect(resibo.style!.fontFamily, 'Manrope');
      expect(find.text('Naay resibo, walay lusot.'), findsOneWidget);
      expect(find.bySemanticsLabel('ResiboBai'), findsWidgets);
    });
  });
}

Brightness _brightness(WidgetTester tester) {
  final BuildContext context = tester.element(find.byType(Scaffold).first);
  return Theme.of(context).brightness;
}
