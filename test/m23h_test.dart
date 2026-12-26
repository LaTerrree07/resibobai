import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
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
  );
}

void main() {
  testWidgets('Retired controls stay removed and core surfaces remain',
      (WidgetTester tester) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository(
      initial: <Screenshot>[_shot(1, filename: 'receipt.png', ocrText: 'Total paid')],
    );
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    // Home shortcuts are present, with Favorites first and no By Category view.
    expect(find.text('Favorites (0)'), findsOneWidget);
    expect(find.text('Chats (0)'), findsOneWidget);
    expect(find.text('By Category'), findsNothing);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.libraryViewScreenshots), findsOneWidget);
    expect(find.text(AppStrings.libraryViewFolders), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('library-filter-button')), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byKey(const ValueKey<String>('library-filter-button')), findsOneWidget);
    final Size filterSize = tester.getSize(
      find.byKey(const ValueKey<String>('library-filter-button')),
    );
    expect(filterSize.width, greaterThanOrEqualTo(48));
    expect(filterSize.height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('search-filter-button')), findsOneWidget);
    expect(find.byType(FilterChip), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
    expect(find.byKey(const ValueKey<String>('search-filter-button')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: DetailsScreen(dependencies: deps, screenshotId: 1),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tags'), findsNothing);
    expect(find.text('Add tags'), findsNothing);
    expect(find.text(AppStrings.changeCategory), findsOneWidget);
    expect(find.text(AppStrings.moveToFolder), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text(AppStrings.folder), findsOneWidget);
    final Size favoriteSize = tester.getSize(
      find.byTooltip(AppStrings.addToFavorites),
    );
    expect(favoriteSize.width, greaterThanOrEqualTo(48));
    expect(favoriteSize.height, greaterThanOrEqualTo(48));

    await tester.ensureVisible(find.text(AppStrings.changeCategory));
    await tester.tap(find.text(AppStrings.changeCategory));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.saveCategory), findsOneWidget);
    expect(find.text('New category'), findsNothing);
    for (final Category c in Category.seeds) {
      expect(find.text(c.name), findsWidgets);
    }
    expect(Category.seeds.length, 8);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    expect(find.text('Manage categories'), findsNothing);
    expect(find.text('Manage tags'), findsNothing);
    expect(find.text(AppStrings.themeLight), findsOneWidget);
    expect(find.text(AppStrings.themeDark), findsOneWidget);
    expect(find.text(AppStrings.themeSystem), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shared filter sheet is usable at 320 dp and 2x text',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(640, 1280);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final FakeScreenshotRepository repo = FakeScreenshotRepository(
      initial: <Screenshot>[
        _shot(1, filename: 'kept.png', ocrText: 'Total'),
        _shot(2, filename: 'other.png', ocrText: 'Other'),
      ],
    );
    await repo.setFavorite(1, true, updatedAt: DateTime.utc(2026, 5, 2));
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('library-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.filterTitle), findsOneWidget);
    expect(tester.takeException(), isNull);

    final Finder favoriteOnly = find.byKey(
      const ValueKey<String>('filter-favorites-only'),
    );
    await tester.ensureVisible(favoriteOnly);
    await tester.pumpAndSettle();
    await tester.tap(favoriteOnly);
    await tester.pumpAndSettle();
    final Finder apply = find.byKey(const ValueKey<String>('filter-apply'));
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.text('kept.png'), findsOneWidget);
    expect(find.text('other.png'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
