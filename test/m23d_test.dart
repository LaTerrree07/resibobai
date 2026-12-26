import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/import_date_filter.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot({
  required int id,
  required String filename,
  int categoryId = Category.othersId,
  bool favorite = false,
  DateTime? importedAt,
  int? folderId,
}) {
  return Screenshot(
    id: id,
    imagePath: 'images/$filename',
    originalFilename: filename,
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    folderId: folderId,
    ocrText: '',
    searchText: '',
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt ?? DateTime.utc(2026, 5, 1, 8, id),
    updatedAt: importedAt ?? DateTime.utc(2026, 5, 1, 8, id),
    fileSizeBytes: 10,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(filename),
    isFavorite: favorite,
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
}

void main() {
  group('M23-D Library view model', () {
    test('has two sections, exits selection and applies filters atomically',
        () async {
      final FakeSettingsRepository sRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(sRepo);
      await settings.load();
      final DateTime now = DateTime.now().toUtc();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(
            id: 1,
            filename: 'receipt.png',
            categoryId: Category.receiptsId,
            favorite: true,
            importedAt: now,
          ),
          _shot(
            id: 2,
            filename: 'chat.png',
            categoryId: Category.chatsId,
            importedAt: now.subtract(const Duration(days: 3)),
          ),
          _shot(
            id: 3,
            filename: 'other.png',
            importedAt: now.subtract(const Duration(days: 10)),
          ),
        ],
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      addTearDown(vm.dispose);
      await vm.refresh();
      expect(vm.section, LibrarySection.screenshots);
      expect(LibrarySection.values.length, 2);
      expect(vm.hasActiveFilters, isFalse);

      await vm.applyFilters(
        categoryId: Category.receiptsId,
        folderId: null,
        unfiledOnly: false,
        includeSubfolders: false,
        favoritesOnly: true,
        dateFilter: const ImportDateFilter.today(),
      );
      expect(vm.items.map((Screenshot s) => s.id), <int>[1]);
      expect(vm.total, 1);
      expect(vm.hasActiveFilters, isTrue);

      expect(vm.enterSelection(1), isTrue);
      vm.selectSection(LibrarySection.folders);
      expect(vm.section, LibrarySection.folders);
      expect(vm.selectionMode, isFalse);
      vm.showScreenshots();
      expect(vm.section, LibrarySection.screenshots);
      expect(vm.hasActiveFilters, isTrue);

      // Invalid custom date ranges leave filters unchanged.
      await vm.applyFilters(
        categoryId: null,
        folderId: null,
        unfiledOnly: false,
        includeSubfolders: false,
        favoritesOnly: false,
        dateFilter: ImportDateFilter.custom(
          start: DateTime(2026, 5, 2),
          end: DateTime(2026, 5, 1),
        ),
      );
      expect(vm.total, 1);
      await vm.clearAllFilters();
      expect(vm.total, 3);
    });
  });

  group('M23-D Library UI', () {
    testWidgets(
      'two views, compact toolbar, filter sheet and Home shortcuts reset view',
      (WidgetTester tester) async {
        final DateTime now = DateTime.now().toUtc();
        final FakeScreenshotRepository repo = FakeScreenshotRepository();
        final Folder work = await repo.createFolder(name: 'Work');
        repo.addForTest(
          _shot(
            id: 1,
            filename: 'receipt.png',
            categoryId: Category.receiptsId,
            favorite: true,
            importedAt: now,
            folderId: work.id,
          ),
        );
        repo.addForTest(
          _shot(
            id: 2,
            filename: 'chat.png',
            categoryId: Category.chatsId,
            importedAt: now.subtract(const Duration(days: 3)),
          ),
        );
        repo.addForTest(
          _shot(
            id: 3,
            filename: 'other.png',
            importedAt: now.subtract(const Duration(days: 10)),
          ),
        );
        final deps = await buildTestDependencies(screenshots: repo);
        await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
        await _settle(tester);

        await tester.tap(find.text('Library'));
        await _settle(tester);

        // Exactly two primary views; no chip-style browsing/filter rows.
        expect(find.byKey(const ValueKey<String>('library-view-screenshots')),
            findsOneWidget);
        expect(find.byKey(const ValueKey<String>('library-view-folders')),
            findsOneWidget);
        expect(find.byType(ChoiceChip), findsNothing);
        expect(find.byType(FilterChip), findsNothing);
        expect(find.text('3 screenshots'), findsOneWidget);
        expect(find.byTooltip(AppStrings.sortBy), findsOneWidget);
        expect(find.byTooltip(AppStrings.listView), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('library-filter-button')),
          findsOneWidget,
        );

        // Switch to Folders, then use a Home category shortcut: Library must
        // return to Screenshots with the category filter applied.
        await tester.tap(
          find.byKey(const ValueKey<String>('library-view-folders')),
        );
        await _settle(tester);
        expect(find.text('1 folder'), findsOneWidget);
        expect(find.text('Work'), findsOneWidget);
        expect(find.byTooltip(AppStrings.sortBy), findsNothing);

        await tester.tap(find.text('Home'));
        await _settle(tester);
        await tester.ensureVisible(find.text('Receipts (1)'));
        await tester.tap(find.text('Receipts (1)'));
        await _settle(tester);
        expect(find.text('1 screenshots'), findsOneWidget);
        expect(find.text('receipt.png'), findsOneWidget);
        expect(find.text('chat.png'), findsNothing);
        expect(find.text('Work'), findsNothing);

        // Filter sheet: Cancel discards changes.
        await tester.tap(
          find.byKey(const ValueKey<String>('library-filter-button')),
        );
        await _settle(tester);
        expect(find.text(AppStrings.filterTitle), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey<String>('filter-category-row')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey<String>('filter-category-1')));
        await _settle(tester);
        await tester.tap(find.text(AppStrings.cancel));
        await _settle(tester);
        expect(find.text('receipt.png'), findsOneWidget);
        expect(find.text('1 screenshots'), findsOneWidget);

        // Reset only changes the draft until Apply.
        await tester.tap(
          find.byKey(const ValueKey<String>('library-filter-button')),
        );
        await _settle(tester);
        await tester.tap(find.text(AppStrings.reset));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
        await _settle(tester);
        expect(find.text('3 screenshots'), findsOneWidget);
        expect(find.text('receipt.png'), findsOneWidget);
        expect(find.text('chat.png'), findsOneWidget);

        // Imported date filter from the sheet.
        await tester.tap(
          find.byKey(const ValueKey<String>('library-filter-button')),
        );
        await _settle(tester);
        await tester.tap(
          find.byKey(const ValueKey<String>('filter-date-row')),
        );
        await _settle(tester);
        await tester.ensureVisible(find.text(AppStrings.dateFilterToday));
        await _settle(tester);
        await tester.tap(find.text(AppStrings.dateFilterToday));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
        await _settle(tester);
        expect(find.text('1 screenshots'), findsOneWidget);
        expect(find.text('receipt.png'), findsOneWidget);
        expect(find.text('chat.png'), findsNothing);

        // Home Favorites shortcut returns to Screenshots with favorites only.
        await tester.tap(find.text('Home'));
        await _settle(tester);
        await tester.ensureVisible(find.text('Favorites (1)'));
        await tester.tap(find.text('Favorites (1)'));
        await _settle(tester);
        expect(find.text('1 screenshots'), findsOneWidget);
        expect(find.text('receipt.png'), findsOneWidget);
        expect(find.text('other.png'), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey<String>('library-filter-button')),
        );
        await _settle(tester);
        final Switch favoritesTile = tester.widget<Switch>(
          find.byKey(const ValueKey<String>('filter-favorites-only')),
        );
        expect(favoritesTile.value, isTrue);
        await tester.tap(find.text(AppStrings.cancel));
        await _settle(tester);

        // Home View all returns to Screenshots with filters cleared.
        await tester.tap(find.text('Home'));
        await _settle(tester);
        await tester.ensureVisible(find.text(AppStrings.viewAll));
        await tester.tap(find.text(AppStrings.viewAll));
        await _settle(tester);
        expect(find.text('3 screenshots'), findsOneWidget);
        expect(find.text('chat.png'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
