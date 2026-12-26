import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_colors.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_dimens.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/theme/app_typography.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/ui/core/widgets/app_widgets.dart';
import 'package:resibobai/ui/core/widgets/screenshot_thumbnail.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

final List<int> _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

Screenshot _shot(
  int id,
  String filename, {
  String ocrText = '',
  OcrStatus status = OcrStatus.recognized,
}) => Screenshot(
  id: id,
  imagePath: 'images/$filename',
  originalFilename: filename,
  categoryId: Category.receiptsId,
  categorySource: CategorySource.automatic,
  ocrText: ocrText,
  searchText: normalizeText(ocrText),
  ocrStatus: status,
  ocrErrorCode: null,
  ocrAttempts: 1,
  importedAt: DateTime.utc(2026, 2, 1, 8, 30),
  updatedAt: DateTime.utc(2026, 2, 1, 8, 30),
  fileSizeBytes: 1024,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename(filename),
);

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
  group('Signature UI v2 tokens and layout', () {
    test('responsive grid drops to one column at enlarged text', () {
      expect(AppLayout.gridColumns(width: 320, textScale: 1.0), 2);
      expect(AppLayout.gridColumns(width: 320, textScale: 2.0), 1);
      expect(AppLayout.gridColumns(width: 720, textScale: 1.0), 3);
      expect(AppLayout.gridColumns(width: 960, textScale: 1.0), 4);
      expect(AppLayout.gridColumns(width: 260, textScale: 1.0), 1);
    });

    test('screen padding is 16 narrow, 20 standard and 24 wide', () {
      expect(AppSpacing.pageHorizontal(320), 16);
      expect(AppSpacing.pageHorizontal(360), 20);
      expect(AppSpacing.pageHorizontal(400), 20);
      expect(AppSpacing.pageHorizontal(800), 24);
    });

    test('selected and secondary control text meet WCAG AA contrast', () {
      // Selected category chip and grouped theme row: on-primary-container on
      // primary-container, both themes.
      expect(
        _contrast(
          AppColors.lightOnPrimaryContainer,
          AppColors.lightPrimaryContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(
          AppColors.darkOnPrimaryContainer,
          AppColors.darkPrimaryContainer,
        ),
        greaterThanOrEqualTo(4.5),
      );
      // Secondary text on card surface, both themes.
      expect(
        _contrast(AppColors.lightTextSecondary, AppColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.darkTextSecondary, AppColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
      // Error text on surface and on the light dialog surface.
      expect(
        _contrast(AppColors.lightError, AppColors.lightSurface),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('primary button is at least 52 dp and expands at 2x text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: AppPrimaryButton(
                  label: 'Import screenshots',
                  icon: Icons.add_photo_alternate_outlined,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final Size size = tester.getSize(find.byType(FilledButton));
      expect(size.height, greaterThanOrEqualTo(AppSizes.primaryButtonMinHeight));
      expect(size.height, greaterThan(52));
    });

    testWidgets('search field is 56 dp tall and chips use a pill shape', (
      tester,
    ) async {
      final ThemeData theme = AppTheme.light();
      final RoundedRectangleBorder chipShape =
          theme.chipTheme.shape! as RoundedRectangleBorder;
      final BorderRadius radius =
          chipShape.borderRadius as BorderRadius;
      expect(radius.topLeft.x, greaterThanOrEqualTo(AppRadius.lg));
      expect(theme.inputDecorationTheme.contentPadding,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16));
    });
  });

  group('Modernized core screens', () {
    testWidgets('Home hero uses the 32/700 style and thumbnails contain', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, 'receipt.png', ocrText: 'Payment 85.00'),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      final Text hero = tester.widget<Text>(
        find.text(AppStrings.homeHeadline),
      );
      expect(hero.style!.fontSize, AppTypography.hero.fontSize);
      expect(hero.style!.fontWeight, AppTypography.hero.fontWeight);
      expect(find.text('1 screenshots in your archive'), findsOneWidget);

      final Image image = tester.widget<Image>(
        find.descendant(
          of: find.byType(ScreenshotThumbnail),
          matching: find.byType(Image),
        ),
      );
      expect(image.fit, BoxFit.contain);

      // Primary import action is at least 52 dp.
      final Size importSize = tester.getSize(
        find.ancestor(
          of: find.text(AppStrings.importScreenshots),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        importSize.height,
        greaterThanOrEqualTo(AppSizes.primaryButtonMinHeight),
      );
    });

    testWidgets('Home search entry opens Search, focuses the field and shows title', (
      tester,
    ) async {
      final deps = await buildTestDependencies();
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.searchEmpty), findsOneWidget);
      expect(find.text(AppStrings.searchTitle), findsWidgets);
      final EditableText field = tester.widget<EditableText>(
        find.byType(EditableText),
      );
      expect(field.focusNode.hasFocus, isTrue);
    });

    testWidgets('Search result card shows category, import date and 3-line snippet', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(
            1,
            'receipt.png',
            ocrText:
                'Reference TEST-000001\nPayment recorded\nAmount 85.00\n'
                'Extra line that should be limited',
          ),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'test-000001');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('1 result'), findsOneWidget);
      expect(find.text('Receipts'), findsWidgets);
      expect(find.text('2026-02-01'), findsOneWidget);
      final Text snippet = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan != null &&
              w.textSpan!.toPlainText().contains('TEST-000001'),
        ),
      );
      expect(snippet.maxLines, 3);
    });

    testWidgets('Details shows View full image and labeled copy/share actions', (
      tester,
    ) async {
      final Directory temp = Directory.systemTemp.createTempSync(
        'resibobai_m13_',
      );
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      final File file = File(storage.absolutePathFor('images/receipt.png'));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(_png);
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, 'receipt.png', ocrText: 'Amount 85.00'),
          _shot(2, 'notext.png', status: OcrStatus.noText),
        ],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.viewFullImage), findsOneWidget);
      expect(find.byTooltip(AppStrings.share), findsOneWidget);
      for (int i = 0;
          i < 25 && find.text(AppStrings.copyText).evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text(AppStrings.copyText));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.copyText), findsOneWidget);
      expect(find.text(AppStrings.share), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(
            key: const ValueKey<String>('no-text'),
            dependencies: deps,
            screenshotId: 2,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.copyText), findsNothing);
    });

    testWidgets('onboarding second page uses the preferred Find it by text copy', (
      tester,
    ) async {
      final deps = await buildTestDependencies(onboardingCompleted: false);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.next));
      await tester.pumpAndSettle();
      expect(find.text('Find it by text.'), findsOneWidget);
    });
  });

  group('Accessible tap actions for single-select rows', () {
    testWidgets('category sheet and theme rows expose a tap action', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final Directory temp = Directory.systemTemp.createTempSync(
        'resibobai_m13_a11y_',
      );
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      final File file = File(storage.absolutePathFor('images/receipt.png'));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(_png);
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, 'receipt.png', ocrText: 'Amount 85.00')],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(AppStrings.changeCategory));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.changeCategory));
      await tester.pumpAndSettle();
      final SemanticsData chats = tester
          .getSemantics(find.bySemanticsLabel('Chats'))
          .getSemanticsData();
      expect(chats.hasAction(SemanticsAction.tap), isTrue);
      expect(chats.flagsCollection.isButton, isTrue);
      expect(chats.flagsCollection.isSelected, Tristate.isFalse);
      final SemanticsData receipts = tester
          .getSemantics(find.bySemanticsLabel('Receipts').last)
          .getSemanticsData();
      expect(receipts.flagsCollection.isSelected, Tristate.isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.settings));
      await tester.pumpAndSettle();
      final SemanticsData light = tester
          .getSemantics(find.bySemanticsLabel('Light theme'))
          .getSemanticsData();
      expect(light.hasAction(SemanticsAction.tap), isTrue);
      expect(light.flagsCollection.isButton, isTrue);
      handle.dispose();
    });
  });

  group('Narrow 320 dp layout at 2x text', () {
    testWidgets('Home, Library, Search, Details and Settings stay usable', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(640, 1280);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final Directory temp = Directory.systemTemp.createTempSync(
        'resibobai_m13_narrow_',
      );
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      for (final String name in <String>['receipt.png', 'chat.png']) {
        final File file = File(storage.absolutePathFor('images/$name'));
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync(_png);
      }
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, 'receipt.png', ocrText: 'Payment 85.00'),
          _shot(2, 'chat.png', ocrText: 'Meeting tomorrow'),
        ],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'payment');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('1 result'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('receipt.png'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.detailsTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(AppStrings.changeCategory));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.changeCategory));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.saveCategory), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(AppStrings.settings));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(AppStrings.aboutApp));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
