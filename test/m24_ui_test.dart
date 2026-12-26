import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/ui/core/widgets/screenshot_thumbnail.dart';
import 'package:resibobai/ui/core/widgets/tonal_controls.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, {String filename = 'shot.png', String ocrText = ''}) {
  return Screenshot(
    id: id,
    imagePath: 'images/$filename',
    originalFilename: filename,
    categoryId: Category.receiptsId,
    categorySource: CategorySource.manual,
    ocrText: ocrText,
    searchText: ocrText.toLowerCase(),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 5, 1),
    updatedAt: DateTime.utc(2026, 5, 1),
    fileSizeBytes: 10,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: filename,
    searchDisplayName: filename.toLowerCase(),
  );
}

Future<FakeScreenshotRepository> _repo() async {
  final FakeScreenshotRepository repo = FakeScreenshotRepository();
  await repo.createFolder(name: 'Work');
  repo.addForTest(_shot(1, filename: 'receipt.png', ocrText: 'Total paid 250'));
  repo.addForTest(_shot(2, filename: 'chat.png', ocrText: 'Message delivered'));
  return repo;
}

void main() {
  group('M24 UI regression', () {
    testWidgets('Home shortcuts expose button semantics and 48 dp targets',
        (WidgetTester tester) async {
      final deps = await buildTestDependencies(screenshots: await _repo());
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      final SemanticsHandle handle = tester.ensureSemantics();
      final SemanticsData favorites = tester
          .getSemantics(
            find.byKey(const ValueKey<String>('home-favorites-shortcut')),
          )
          .getSemanticsData();
      expect(favorites.flagsCollection.isButton, isTrue);
      expect(favorites.label, contains('Favorites'));
      final SemanticsData chats = tester
          .getSemantics(find.bySemanticsLabel('Chats, 0 screenshots'))
          .getSemanticsData();
      expect(chats.flagsCollection.isButton, isTrue);
      handle.dispose();

      final Size favoritesSize = tester.getSize(
        find.byKey(const ValueKey<String>('home-favorites-shortcut')),
      );
      expect(favoritesSize.height, greaterThanOrEqualTo(48));
      expect(find.byType(ActionChip), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.text(AppStrings.viewAllCategories), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Library toolbar controls keep 48 dp targets and no chips',
        (WidgetTester tester) async {
      final deps = await buildTestDependencies(screenshots: await _repo());
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      for (final String key in <String>[
        'library-view-screenshots',
        'library-view-folders',
        'library-filter-button',
      ]) {
        final Size size = tester.getSize(find.byKey(ValueKey<String>(key)));
        expect(size.height, greaterThanOrEqualTo(48), reason: key);
        expect(size.width, greaterThanOrEqualTo(48), reason: key);
      }
      expect(find.byType(ActionChip), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byIcon(Icons.check), findsNothing);
      expect(find.byIcon(Icons.check_circle), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Grid thumbnails keep bounded decode sizes',
        (WidgetTester tester) async {
      final deps = await buildTestDependencies(screenshots: await _repo());
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      final Iterable<ScreenshotThumbnail> thumbnails = tester
          .widgetList<ScreenshotThumbnail>(find.byType(ScreenshotThumbnail));
      expect(thumbnails, isNotEmpty);
      for (final ScreenshotThumbnail thumbnail in thumbnails) {
        expect(thumbnail.cacheWidth, greaterThan(0));
        expect(thumbnail.cacheWidth, lessThanOrEqualTo(320));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Details overlay action is 48 dp and no custom tag controls',
        (WidgetTester tester) async {
      final Directory temp = Directory.systemTemp.createTempSync('resibobai_m24_');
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
      file.writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
      final deps = await buildTestDependencies(
        screenshots: await _repo(),
        storage: storage,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.viewFullImage), findsOneWidget);
      final Finder chip = find
          .ancestor(
            of: find.text(AppStrings.viewFullImage),
            matching: find.byType(InkWell),
          )
          .first;
      final Size chipSize = tester.getSize(chip);
      expect(chipSize.height, greaterThanOrEqualTo(48));
      expect(chipSize.width, greaterThanOrEqualTo(48));
      expect(find.text('Tags'), findsNothing);
      for (int i = 0; i < 10 && find.text(AppStrings.addNote).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(find.text(AppStrings.addNote), findsOneWidget);
      final Size share = tester.getSize(find.byTooltip(AppStrings.share));
      expect(share.width, greaterThanOrEqualTo(48));
      expect(share.height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Reduced motion removes decorative animation duration',
        (WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Column(
                children: <Widget>[
                  TonalSegmentedControl<String>(
                    selected: 'a',
                    onChanged: _noopString,
                    segments: <TonalSegment<String>>[
                      TonalSegment<String>(value: 'a', label: 'One'),
                      TonalSegment<String>(value: 'b', label: 'Two'),
                    ],
                  ),
                  TonalChoiceTile(
                    label: 'Choice',
                    selected: true,
                    onTap: _noopTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Iterable<AnimatedContainer> animated = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer));
      expect(animated, isNotEmpty);
      for (final AnimatedContainer container in animated) {
        expect(container.duration, Duration.zero);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Core screens render at 320 dp and 2x text without overflow',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(640, 1280);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
        ThemeMode.system,
      ]) {
        final deps = await buildTestDependencies(
          screenshots: await _repo(),
          themeMode: mode,
        );
        await tester.pumpWidget(
          ResiboBaiApp(key: ValueKey<ThemeMode>(mode), dependencies: deps),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'home $mode');

        await tester.tap(find.text('Library'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'library $mode');

        final Finder foldersSegment = find.byKey(
          const ValueKey<String>('library-view-folders'),
        );
        await tester.ensureVisible(foldersSegment);
        await tester.pumpAndSettle();
        await tester.tap(foldersSegment);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'folders $mode');

        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'search $mode');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Library metadata and toolbar actions share one row at normal width',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final deps = await buildTestDependencies(screenshots: await _repo());
        await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Library'));
        await tester.pumpAndSettle();

        final Offset countCenter = tester.getCenter(
          find.text('2 screenshots'),
        );
        final Offset filterCenter = tester.getCenter(
          find.byKey(const ValueKey<String>('library-filter-button')),
        );
        final Offset sortCenter = tester.getCenter(
          find.byTooltip(AppStrings.sortBy),
        );
        final Offset gridCenter = tester.getCenter(
          find.byTooltip(AppStrings.listView),
        );

        expect(filterCenter.dx, greaterThan(countCenter.dx));
        expect(sortCenter.dx, greaterThan(countCenter.dx));
        expect(gridCenter.dx, greaterThan(countCenter.dx));
        expect(
          (countCenter.dy - filterCenter.dy).abs(),
          lessThan(24),
          reason: 'metadata and filter should share one row',
        );
        expect(
          (sortCenter.dy - filterCenter.dy).abs(),
          lessThan(8),
          reason: 'toolbar actions should align',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}

void _noopTap() {}

void _noopString(String _) {}
