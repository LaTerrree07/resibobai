import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(
  int id, {
  String? filename,
  int categoryId = Category.othersId,
  String ocrText = '',
  bool favorite = false,
  OcrStatus ocrStatus = OcrStatus.recognized,
  DateTime? importedAt,
}) {
  final String name = filename ?? 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: ocrStatus,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt ?? DateTime.utc(2026, 2, 1, 8, id),
    updatedAt: importedAt ?? DateTime.utc(2026, 2, 1, 8, id),
    fileSizeBytes: 100,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
    isFavorite: favorite,
  );
}

void main() {
  group('Favorites repository', () {
    test('favorite, unfavorite and idempotent repeated set', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1), _shot(2, favorite: true)],
      );
      expect((await repo.getById(1))!.isFavorite, isFalse);
      await repo.setFavorite(1, true, updatedAt: DateTime.utc(2026, 2, 2));
      await repo.setFavorite(1, true, updatedAt: DateTime.utc(2026, 2, 2));
      expect(await repo.countReady(favoritesOnly: true), 2);
      expect((await repo.getById(1))!.isFavorite, isTrue);
      await repo.setFavorite(1, false, updatedAt: DateTime.utc(2026, 2, 3));
      expect(await repo.countReady(favoritesOnly: true), 1);
      expect((await repo.getById(1))!.isFavorite, isFalse);
    });

    test('filters combine with category and query', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(
            1,
            ocrText: 'payment one',
            categoryId: Category.receiptsId,
            favorite: true,
          ),
          _shot(
            2,
            ocrText: 'payment two',
            categoryId: Category.receiptsId,
            favorite: false,
          ),
          _shot(
            3,
            ocrText: 'payment three',
            categoryId: Category.othersId,
            favorite: true,
          ),
        ],
      );
      expect(
        (await repo.readyScreenshots(
          categoryId: Category.receiptsId,
          favoritesOnly: true,
          sort: LibrarySortOrder.newestFirst,
          limit: 30,
          offset: 0,
        )).map((s) => s.id),
        <int>[1],
      );
      expect(
        await repo.countReady(
          categoryId: Category.receiptsId,
          favoritesOnly: true,
        ),
        1,
      );
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'payment',
          favoritesOnly: true,
        ),
        2,
      );
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'payment',
          categoryId: Category.receiptsId,
          favoritesOnly: true,
        ),
        1,
      );
    });

    test('OCR completion and category changes preserve favorite flag', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, favorite: true, ocrStatus: OcrStatus.pending),
        ],
      );
      await repo.claimForOcr(1, DateTime.utc(2026, 2, 2));
      await repo.completeOcr(
        id: 1,
        rawText: 'Payment',
        normalizedText: 'payment',
        categoryId: Category.receiptsId,
        updatedAt: DateTime.utc(2026, 2, 2),
      );
      await repo.updateCategory(
        1,
        Category.notesId,
        manual: true,
        updatedAt: DateTime.utc(2026, 2, 3),
      );
      final Screenshot row = (await repo.getById(1))!;
      expect(row.isFavorite, isTrue);
      expect(row.categoryId, Category.notesId);
      expect(row.ocrText, 'Payment');
    });

    test('deleting a record removes it from favorites', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, favorite: true), _shot(2)],
      );
      await repo.markDeleting(1, DateTime.utc(2026, 2, 2));
      await repo.removeRecord(1);
      expect(await repo.countReady(favoritesOnly: true), 0);
      expect(await repo.getById(1), isNull);
    });
  });

  group('Favorites view models', () {
    test('library and search filter favorites with counts', () async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(settingsRepo);
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, ocrText: 'receipt alpha', favorite: true),
          _shot(2, ocrText: 'receipt beta'),
        ],
      );
      final LibraryViewModel library = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await Future<void>.delayed(Duration.zero);
      expect(library.allTotal, 2);
      await library.selectFavoritesOnly(true);
      expect(library.total, 1);
      expect(library.items.map((s) => s.id), <int>[1]);
      await library.setFavorite(library.items.first, false);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(library.total, 0);

      final SearchViewModel search = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      search.setQuery('receipt');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(search.total, 2);
      await search.selectFavoritesOnly(true);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(search.total, 0);
      await search.selectFavoritesOnly(false);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(search.total, 2);
      library.dispose();
      search.dispose();
    });

    test('search browses favorites without a query', () async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(settingsRepo);
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, favorite: true),
          _shot(2),
          _shot(3, favorite: true),
        ],
      );
      final SearchViewModel search = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      expect(search.showsResults, isFalse);
      await search.selectFavoritesOnly(true);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(search.showsResults, isTrue);
      expect(search.total, 2);
      expect(search.results.map((s) => s.id), <int>[3, 1]);
      search.clearQuery();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(search.total, 2);
      await search.selectFavoritesOnly(false);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(search.showsResults, isFalse);
      search.dispose();
    });
  });

  group('Favorites UI', () {
    testWidgets('details toggles the favorite star with feedback', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, ocrText: 'Total 10')],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip(AppStrings.addToFavorites), findsOneWidget);

      await tester.tap(find.byTooltip(AppStrings.addToFavorites));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.addedToFavorites), findsOneWidget);
      expect((await repo.getById(1))!.isFavorite, isTrue);
      expect(find.byTooltip(AppStrings.removeFromFavorites), findsOneWidget);

      await tester.tap(find.byTooltip(AppStrings.removeFromFavorites));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.removedFromFavorites), findsOneWidget);
      expect((await repo.getById(1))!.isFavorite, isFalse);
      expect(find.byTooltip(AppStrings.addToFavorites), findsOneWidget);
    });

    testWidgets('home shortcut and library favorites chip work', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, filename: 'fav.png', favorite: true),
          _shot(2, filename: 'plain.png'),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      final Finder favoriteShortcut = find.text('Favorites (1)');
      expect(favoriteShortcut, findsOneWidget);
      await tester.ensureVisible(favoriteShortcut);
      await tester.tap(favoriteShortcut);
      await tester.pumpAndSettle();
      expect(find.text('fav.png'), findsOneWidget);
      expect(find.text('plain.png'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('library-filter-button')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('library-filter-button')),
      );
      await tester.pumpAndSettle();
      final SwitchListTile favoritesTile = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey<String>('filter-favorites-only')),
      );
      expect(favoritesTile.value, isTrue);
      await tester.tap(find.text(AppStrings.cancel));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
