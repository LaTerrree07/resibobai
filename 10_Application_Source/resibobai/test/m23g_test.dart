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
    categoryId: Category.othersId,
    categorySource: CategorySource.automatic,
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
  testWidgets('Home prioritizes search, import, favorites, shortcuts, recent',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final deps = await buildTestDependencies(
      screenshots: FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, filename: 'recent.png'),
        ],
      ),
    );
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    final double searchY = tester.getTopLeft(find.byType(TextField)).dy;
    final double importY = tester
        .getTopLeft(find.text(AppStrings.importScreenshots))
        .dy;
    final double favoritesY = tester.getTopLeft(find.text('Favorites (0)')).dy;
    final double categoryY = tester.getTopLeft(find.text('Chats (0)')).dy;
    final double recentY = tester
        .getTopLeft(find.text(AppStrings.recentSection))
        .dy;
    final double summaryY = tester
        .getTopLeft(find.text('1 screenshots in your archive'))
        .dy;
    expect(searchY, lessThan(importY));
    expect(importY, lessThan(favoritesY));
    expect(favoritesY, lessThan(categoryY));
    expect(categoryY, lessThan(recentY));
    expect(recentY, lessThan(summaryY));
    expect(find.text('recent.png'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Details orders image, name, favorite, category/folder, note, text, actions',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final FakeScreenshotRepository repo = FakeScreenshotRepository(
      initial: <Screenshot>[_shot(1, filename: 'named.png', ocrText: 'OCR body')],
    );
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DetailsScreen(dependencies: deps, screenshotId: 1),
      ),
    );
    await tester.pumpAndSettle();

    final double nameY = tester.getTopLeft(find.text('named.png')).dy;
    final double favoriteY = tester
        .getTopLeft(find.byTooltip(AppStrings.addToFavorites))
        .dy;
    final double categoryY = tester
        .getTopLeft(find.text(AppStrings.changeCategory))
        .dy;
    final double folderY = tester
        .getTopLeft(find.text(AppStrings.moveToFolder))
        .dy;
    final double noteY = tester
        .getTopLeft(find.text(AppStrings.personalNote))
        .dy;
    final double ocrY = tester
        .getTopLeft(find.text(AppStrings.recognizedText))
        .dy;
    final double copyY = tester.getTopLeft(find.text(AppStrings.copyText)).dy;

    expect(nameY, lessThan(categoryY));
    expect(favoriteY, lessThan(categoryY));
    expect(categoryY, lessThan(folderY));
    expect(folderY, lessThan(noteY));
    expect(noteY, lessThan(ocrY));
    expect(ocrY, lessThan(copyY));
    // One compact category/folder card with import date.
    expect(find.text('Category'), findsOneWidget);
    expect(find.text(AppStrings.folder), findsOneWidget);
    expect(find.textContaining('Imported:'), findsOneWidget);
    expect(find.text(AppStrings.unfiled), findsOneWidget);
    expect(find.text('OCR body'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings has no custom category or tag management entries',
      (WidgetTester tester) async {
    final deps = await buildTestDependencies(
      screenshots: FakeScreenshotRepository(),
    );
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.manageTags), findsNothing);
    expect(find.text('Manage categories'), findsNothing);
    expect(find.text('Manage tags'), findsNothing);
    expect(find.text(AppStrings.themeLight), findsOneWidget);
    expect(find.text(AppStrings.themeDark), findsOneWidget);
    expect(find.text(AppStrings.themeSystem), findsOneWidget);
    expect(find.text(AppStrings.archiveSection), findsOneWidget);
    expect(find.text(AppStrings.searchHistory), findsWidgets);
    expect(find.text(AppStrings.storagePrivacy), findsOneWidget);
    expect(find.text(AppStrings.aboutApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
