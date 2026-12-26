import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/search_view_model.dart';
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
  String ocrText = '',
  String personalNote = '',
  String? displayName,
  String legacyCategory = '',
  String legacyTags = '',
  int categoryId = Category.othersId,
  int? folderId,
  bool favorite = false,
  DateTime? importedAt,
}) {
  return Screenshot(
    id: id,
    imagePath: 'images/$filename',
    originalFilename: filename,
    displayName: displayName,
    searchDisplayName: displayName == null ? '' : normalizeText(displayName),
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    folderId: folderId,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt ?? DateTime.utc(2026, 5, 1, 8, id),
    updatedAt: importedAt ?? DateTime.utc(2026, 5, 1, 8, id),
    fileSizeBytes: 10,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(filename),
    isFavorite: favorite,
    personalNote: personalNote,
    searchNote: normalizeText(personalNote),
    legacyCategory: legacyCategory,
    searchLegacyCategory: normalizeText(legacyCategory),
    legacyTags: legacyTags,
    searchLegacyTags: normalizeText(legacyTags),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final Finder finder = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  group('M23-F shared filters in view models', () {
    test('LibraryViewModel folder scope, Unfiled and combined filters',
        () async {
      final SettingsController settings = SettingsController(
        FakeSettingsRepository(),
      );
      await settings.load();
      final DateTime now = DateTime.now().toUtc();
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder receipts = await repo.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      final Folder archive = await repo.createFolder(name: 'Archive');
      repo.addForTest(
        _shot(
          id: 1,
          filename: 'work.png',
          folderId: work.id,
          categoryId: Category.receiptsId,
          favorite: true,
          importedAt: now,
        ),
      );
      repo.addForTest(
        _shot(
          id: 2,
          filename: 'nested.png',
          folderId: receipts.id,
          categoryId: Category.chatsId,
          importedAt: now.subtract(const Duration(days: 3)),
        ),
      );
      repo.addForTest(
        _shot(
          id: 3,
          filename: 'unfiled.png',
          categoryId: Category.notesId,
          importedAt: now.subtract(const Duration(days: 10)),
        ),
      );
      repo.addForTest(
        _shot(
          id: 4,
          filename: 'archive.png',
          folderId: archive.id,
          categoryId: Category.receiptsId,
          favorite: true,
          importedAt: now,
        ),
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      addTearDown(vm.dispose);
      await vm.refresh();

      await vm.applyFilters(
        categoryId: null,
        folderId: work.id,
        unfiledOnly: false,
        includeSubfolders: false,
        favoritesOnly: false,
        dateFilter: const ImportDateFilter.allTime(),
      );
      expect(vm.items.map((Screenshot s) => s.id), <int>[1]);
      expect(vm.hasActiveFilters, isTrue);

      await vm.applyFilters(
        categoryId: null,
        folderId: work.id,
        unfiledOnly: false,
        includeSubfolders: true,
        favoritesOnly: false,
        dateFilter: const ImportDateFilter.allTime(),
      );
      expect(vm.items.map((Screenshot s) => s.id).toSet(), <int>{1, 2});
      expect(vm.includeDescendantFolders, isTrue);

      await vm.applyFilters(
        categoryId: null,
        folderId: null,
        unfiledOnly: true,
        includeSubfolders: true,
        favoritesOnly: false,
        dateFilter: const ImportDateFilter.allTime(),
      );
      expect(vm.items.map((Screenshot s) => s.id), <int>[3]);
      expect(vm.includeDescendantFolders, isFalse);

      await vm.applyFilters(
        categoryId: Category.receiptsId,
        folderId: work.id,
        unfiledOnly: false,
        includeSubfolders: true,
        favoritesOnly: true,
        dateFilter: const ImportDateFilter.today(),
      );
      expect(vm.items.map((Screenshot s) => s.id), <int>[1]);

      await vm.clearAllFilters();
      expect(vm.hasActiveFilters, isFalse);
      expect(vm.folderFilterId, isNull);
      expect(vm.unfiledOnly, isFalse);
      expect(vm.includeDescendantFolders, isFalse);
      expect(vm.total, 4);
    });

    test('SearchViewModel combined filters keep all search fields unique',
        () async {
      final SettingsController settings = SettingsController(
        FakeSettingsRepository(),
      );
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder nested = await repo.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      repo.addForTest(
        _shot(
          id: 1,
          filename: 'work.png',
          folderId: work.id,
          ocrText: 'receipt alpha',
          personalNote: 'my note',
          displayName: 'Tax Folder',
          legacyCategory: 'Bills',
          legacyTags: 'tax 2026',
          categoryId: Category.receiptsId,
          favorite: true,
        ),
      );
      repo.addForTest(
        _shot(
          id: 2,
          filename: 'nested.png',
          folderId: nested.id,
          ocrText: 'receipt beta',
          categoryId: Category.chatsId,
        ),
      );
      repo.addForTest(
        _shot(id: 3, filename: 'loose.png', ocrText: 'receipt gamma'),
      );

      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      addTearDown(vm.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      vm.setQuery('receipt');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 3);

      await vm.applyFilters(
        categoryId: Category.receiptsId,
        folderId: work.id,
        unfiledOnly: false,
        includeSubfolders: true,
        favoritesOnly: true,
        dateFilter: const ImportDateFilter.allTime(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((Screenshot s) => s.id), <int>[1]);
      expect(vm.total, 1);

      // Every preserved search field still matches through the same query.
      for (final String query in <String>[
        'tax folder',
        'my note',
        'work.png',
        'alpha',
        'bills',
        'tax 2026',
      ]) {
        vm.setQuery(query);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        // Filters are still active (folder Work, category Receipts, favorite).
        expect(vm.results.map((Screenshot s) => s.id), <int>[1],
            reason: 'query "$query"');
        expect(
          vm.results.map((Screenshot s) => s.id).toSet().length,
          vm.results.length,
        );
      }

      await vm.clearAllFilters();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.folderFilterId, isNull);
      expect(vm.unfiledOnly, isFalse);
      expect(vm.includeDescendantFolders, isFalse);
    });
  });

  group('M23-F shared filter sheet UI', () {
    testWidgets('Library and Search use the same sheet with all filters',
        (WidgetTester tester) async {
      final DateTime now = DateTime.now().toUtc();
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder receipts = await repo.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      final Folder archive = await repo.createFolder(name: 'Archive');
      repo.addForTest(
        _shot(
          id: 1,
          filename: 'work_receipt.png',
          folderId: work.id,
          categoryId: Category.receiptsId,
          favorite: true,
          importedAt: now,
          ocrText: 'receipt alpha',
          legacyTags: 'tax 2026',
        ),
      );
      repo.addForTest(
        _shot(
          id: 2,
          filename: 'nested_chat.png',
          folderId: receipts.id,
          categoryId: Category.chatsId,
          importedAt: now.subtract(const Duration(days: 2)),
          ocrText: 'receipt beta',
        ),
      );
      repo.addForTest(
        _shot(
          id: 3,
          filename: 'unfiled_note.png',
          categoryId: Category.notesId,
          importedAt: now.subtract(const Duration(days: 5)),
          ocrText: 'receipt gamma',
        ),
      );
      repo.addForTest(
        _shot(
          id: 4,
          filename: 'archive_receipt.png',
          folderId: archive.id,
          categoryId: Category.receiptsId,
          favorite: true,
          importedAt: now.subtract(const Duration(days: 1)),
          ocrText: 'receipt delta',
        ),
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await _settle(tester);

      // Library filter sheet: folder scope and include subfolders.
      await tester.tap(find.text('Library'));
      await _settle(tester);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      await _tapKey(tester, 'library-filter-button');
      expect(find.text(AppStrings.filterTitle), findsOneWidget);
      expect(find.text(AppStrings.category), findsOneWidget);
      expect(find.text(AppStrings.folder), findsOneWidget);
      expect(find.text(AppStrings.importedDate), findsOneWidget);
      expect(find.text(AppStrings.favoritesOnly), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      await _tapKey(tester, 'filter-folder-row');
      await _tapKey(tester, 'filter-folder-${work.id}');
      await _tapKey(tester, 'filter-apply');
      expect(find.text('1 screenshots'), findsOneWidget);
      expect(find.text('work_receipt.png'), findsOneWidget);

      await _tapKey(tester, 'library-filter-button');
      await _tapKey(tester, 'filter-folder-row');
      await _tapKey(tester, 'filter-folder-${work.id}');
      await _tapKey(tester, 'filter-include-subfolders');
      await _tapKey(tester, 'filter-apply');
      expect(find.text('2 screenshots'), findsOneWidget);
      expect(find.text('nested_chat.png'), findsOneWidget);

      // Unfiled folder option.
      await _tapKey(tester, 'library-filter-button');
      await _tapKey(tester, 'filter-folder-row');
      await _tapKey(tester, 'filter-folder-unfiled');
      await _tapKey(tester, 'filter-apply');
      expect(find.text('1 screenshots'), findsOneWidget);
      expect(find.text('unfiled_note.png'), findsOneWidget);

      // Cancel keeps filters; Reset needs Apply.
      await _tapKey(tester, 'library-filter-button');
      await _tapKey(tester, 'filter-folder-row');
      await _tapKey(tester, 'filter-folder-all');
      await _tapKey(tester, 'filter-cancel');
      expect(find.text('unfiled_note.png'), findsOneWidget);
      await _tapKey(tester, 'library-filter-button');
      await _tapKey(tester, 'filter-reset');
      await _tapKey(tester, 'filter-apply');
      expect(find.text('4 screenshots'), findsOneWidget);

      // Search uses the same sheet and all five filters together.
      await tester.tap(find.text('Search'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).first, 'receipt');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      expect(find.text(AppStrings.searchResultCount(4)), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byType(ActionChip), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);

      await _tapKey(tester, 'search-filter-button');
      expect(find.text(AppStrings.filterTitle), findsOneWidget);
      await _tapKey(tester, 'filter-folder-row');
      await _tapKey(tester, 'filter-folder-${work.id}');
      await _tapKey(tester, 'filter-apply');
      expect(find.text(AppStrings.searchResultCount(1)), findsOneWidget);
      expect(find.text('work_receipt.png'), findsOneWidget);
      expect(find.text('nested_chat.png'), findsNothing);

      await _tapKey(tester, 'search-filter-button');
      await _tapKey(tester, 'filter-include-subfolders');
      await _tapKey(tester, 'filter-apply');
      expect(find.text(AppStrings.searchResultCount(2)), findsOneWidget);
      expect(find.text('nested_chat.png'), findsOneWidget);

      await _tapKey(tester, 'search-filter-button');
      await _tapKey(tester, 'filter-category-row');
      await _tapKey(tester, 'filter-category-2');
      await _tapKey(tester, 'filter-favorites-only');
      await _tapKey(tester, 'filter-date-row');
      await _tapKey(tester, 'filter-date-today');
      await _tapKey(tester, 'filter-apply');
      expect(find.text(AppStrings.searchResultCount(1)), findsOneWidget);
      expect(find.text('work_receipt.png'), findsOneWidget);
      expect(find.text('archive_receipt.png'), findsNothing);

      // Legacy tag search uses the same global Search and filters.
      await tester.enterText(find.byType(TextField).first, 'tax 2026');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      expect(find.text(AppStrings.searchResultCount(1)), findsOneWidget);
      expect(find.text(AppStrings.legacyTagMatch), findsOneWidget);

      // Home category shortcut opens Library Screenshots with the category
      // selected in the shared sheet.
      await tester.tap(find.text('Home'));
      await _settle(tester);
      await tester.ensureVisible(find.text('Receipts (2)'));
      await tester.tap(find.text('Receipts (2)'));
      await _settle(tester);
      expect(find.text('2 screenshots'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('library-view-screenshots')),
          findsOneWidget);
      await _tapKey(tester, 'library-filter-button');
      await _tapKey(tester, 'filter-category-row');
      final SemanticsHandle handle = tester.ensureSemantics();
      final SemanticsData selected = tester
          .getSemantics(
            find.byKey(const ValueKey<String>('filter-category-2')),
          )
          .getSemanticsData();
      expect(selected.flagsCollection.isSelected, Tristate.isTrue);
      handle.dispose();
      await _tapKey(tester, 'filter-cancel');
      expect(tester.takeException(), isNull);
    });
  });
}
