import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/search_snippet.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/models/tag.dart';
import 'package:resibobai/data/repositories/screenshot_repository.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot shot({
  required int id,
  String? filename,
  int categoryId = Category.othersId,
  String ocrText = '',
  OcrStatus status = OcrStatus.recognized,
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
    ocrStatus: status,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt ?? DateTime.utc(2026, 1, 1, 0, id),
    updatedAt: importedAt ?? DateTime.utc(2026, 1, 1, 0, id),
    fileSizeBytes: 100,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
  );
}

/// Repository wrapper that delays search responses per call so stale-result
/// handling can be tested deterministically.
class _DelayedSearchRepository implements ScreenshotRepository {
  _DelayedSearchRepository(this._inner);

  final FakeScreenshotRepository _inner;
  final List<Completer<void>> gates = <Completer<void>>[];

  @override
  Future<List<Screenshot>> searchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  }) async {
    final Completer<void> gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    return _inner.searchReady(
      normalizedQuery: normalizedQuery,
      categoryId: categoryId,
      favoritesOnly: favoritesOnly,
      tagId: tagId,
      importedFromMs: importedFromMs,
      importedToMs: importedToMs,
      folderId: folderId,
      unfiledOnly: unfiledOnly,
      includeDescendantFolders: includeDescendantFolders,
      sort: sort,
      limit: limit,
      offset: offset,
    );
  }

  @override
  Future<int> countSearchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
  }) async {
    return _inner.countSearchReady(
      normalizedQuery: normalizedQuery,
      categoryId: categoryId,
      favoritesOnly: favoritesOnly,
      tagId: tagId,
      importedFromMs: importedFromMs,
      importedToMs: importedToMs,
      folderId: folderId,
      unfiledOnly: unfiledOnly,
      includeDescendantFolders: includeDescendantFolders,
    );
  }

  @override
  void addListener(VoidCallback listener) => _inner.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => _inner.removeListener(listener);
  @override
  Future<List<Category>> categories() => _inner.categories();
  @override
  Future<Category> createCategory(String name) => _inner.createCategory(name);
  @override
  Future<void> renameCategory(int id, String name) =>
      _inner.renameCategory(id, name);
  @override
  Future<int> deleteCategory(int id) => _inner.deleteCategory(id);
  @override
  Future<int> countForCategory(int categoryId) =>
      _inner.countForCategory(categoryId);
  @override
  Future<List<Folder>> allFolders() => _inner.allFolders();
  @override
  Future<List<Folder>> childFolders(int? parentId) =>
      _inner.childFolders(parentId);
  @override
  Future<List<Folder>> folderPath(int folderId) => _inner.folderPath(folderId);
  @override
  Future<Folder> createFolder({
    required String name,
    int? parentId,
    DateTime? now,
  }) => _inner.createFolder(name: name, parentId: parentId, now: now);
  @override
  Future<void> renameFolder(int id, String name, {DateTime? now}) =>
      _inner.renameFolder(id, name, now: now);
  @override
  Future<void> moveFolder(int id, int? newParentId, {DateTime? now}) =>
      _inner.moveFolder(id, newParentId, now: now);
  @override
  Future<List<String>> folderMoveConflicts(int id, int? newParentId) =>
      _inner.folderMoveConflicts(id, newParentId);
  @override
  Future<List<String>> folderDeleteConflicts(int id) =>
      _inner.folderDeleteConflicts(id);
  @override
  Future<FolderDeleteResult> deleteFolder(int id, {DateTime? now}) =>
      _inner.deleteFolder(id, now: now);
  @override
  Future<void> moveScreenshotToFolder(
    int screenshotId,
    int? folderId, {
    DateTime? updatedAt,
  }) => _inner.moveScreenshotToFolder(
    screenshotId,
    folderId,
    updatedAt: updatedAt,
  );
  @override
  Future<void> removeScreenshotFromFolder(
    int screenshotId, {
    DateTime? updatedAt,
  }) => _inner.removeScreenshotFromFolder(
    screenshotId,
    updatedAt: updatedAt,
  );
  @override
  Future<int> moveScreenshotsToFolder(
    List<int> ids,
    int? folderId, {
    DateTime? updatedAt,
  }) => _inner.moveScreenshotsToFolder(
    ids,
    folderId,
    updatedAt: updatedAt,
  );
  @override
  Future<FolderCounts> folderCounts(int folderId) =>
      _inner.folderCounts(folderId);
  @override
  Future<List<int>> folderSubtreeIds(int folderId) =>
      _inner.folderSubtreeIds(folderId);
  @override
  Future<int> unfiledCount() => _inner.unfiledCount();
  @override
  Future<Screenshot?> getById(int id) => _inner.getById(id);
  @override
  Future<int> createImporting({
    required String imagePath,
    required String originalFilename,
    required DateTime importedAt,
    int? folderId,
  }) => _inner.createImporting(
    imagePath: imagePath,
    originalFilename: originalFilename,
    importedAt: importedAt,
    folderId: folderId,
  );
  @override
  Future<void> markReady(
    int id,
    int fileSizeBytes,
    DateTime updatedAt, {
    String? contentSha256,
  }) => _inner.markReady(
    id,
    fileSizeBytes,
    updatedAt,
    contentSha256: contentSha256,
  );
  @override
  Future<void> setContentSha256(int id, String sha256) =>
      _inner.setContentSha256(id, sha256);
  @override
  Future<List<Screenshot>> screenshotsMissingHash({required int limit}) =>
      _inner.screenshotsMissingHash(limit: limit);
  @override
  Future<List<Screenshot>> readyBySize(int sizeBytes) =>
      _inner.readyBySize(sizeBytes);
  @override
  Future<void> removeIncomplete(int id) => _inner.removeIncomplete(id);
  @override
  Future<List<Screenshot>> importingScreenshots() =>
      _inner.importingScreenshots();
  @override
  Future<List<Screenshot>> deletingScreenshots() =>
      _inner.deletingScreenshots();
  @override
  Future<List<Screenshot>> readyScreenshots({
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  }) => _inner.readyScreenshots(
    categoryId: categoryId,
    favoritesOnly: favoritesOnly,
    tagId: tagId,
    importedFromMs: importedFromMs,
    importedToMs: importedToMs,
    folderId: folderId,
    unfiledOnly: unfiledOnly,
    includeDescendantFolders: includeDescendantFolders,
    sort: sort,
    limit: limit,
    offset: offset,
  );
  @override
  Future<int> countReady({
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
  }) => _inner.countReady(
    categoryId: categoryId,
    favoritesOnly: favoritesOnly,
    tagId: tagId,
    importedFromMs: importedFromMs,
    importedToMs: importedToMs,
    folderId: folderId,
    unfiledOnly: unfiledOnly,
    includeDescendantFolders: includeDescendantFolders,
  );
  @override
  Future<List<Tag>> tags() => _inner.tags();
  @override
  Future<List<Tag>> tagsForScreenshot(int screenshotId) =>
      _inner.tagsForScreenshot(screenshotId);
  @override
  Future<Tag> createTag(String name) => _inner.createTag(name);
  @override
  Future<void> renameTag(int id, String name) => _inner.renameTag(id, name);
  @override
  Future<int> deleteTag(int id) => _inner.deleteTag(id);
  @override
  Future<void> attachTag(int screenshotId, int tagId) =>
      _inner.attachTag(screenshotId, tagId);
  @override
  Future<void> detachTag(int screenshotId, int tagId) =>
      _inner.detachTag(screenshotId, tagId);
  @override
  Future<List<TagCount>> tagCounts() => _inner.tagCounts();
  @override
  Future<OcrStatusCounts> ocrStatusCounts() => _inner.ocrStatusCounts();
  @override
  Future<List<CategoryCount>> categoryCounts() => _inner.categoryCounts();
  @override
  Future<List<Screenshot>> pendingOcr() => _inner.pendingOcr();
  @override
  Future<int> resetInterruptedOcr(DateTime updatedAt) =>
      _inner.resetInterruptedOcr(updatedAt);
  @override
  Future<bool> claimForOcr(int id, DateTime updatedAt) =>
      _inner.claimForOcr(id, updatedAt);
  @override
  Future<bool> completeOcr({
    required int id,
    required String rawText,
    required String normalizedText,
    required int categoryId,
    required DateTime updatedAt,
  }) => _inner.completeOcr(
    id: id,
    rawText: rawText,
    normalizedText: normalizedText,
    categoryId: categoryId,
    updatedAt: updatedAt,
  );
  @override
  Future<bool> completeOcrNoText({
    required int id,
    required int fallbackCategoryId,
    required DateTime updatedAt,
  }) => _inner.completeOcrNoText(
    id: id,
    fallbackCategoryId: fallbackCategoryId,
    updatedAt: updatedAt,
  );
  @override
  Future<bool> markOcrFailed({
    required int id,
    required String errorCode,
    required DateTime updatedAt,
  }) => _inner.markOcrFailed(
    id: id,
    errorCode: errorCode,
    updatedAt: updatedAt,
  );
  @override
  Future<bool> requeueFailedOcr(int id, DateTime updatedAt) =>
      _inner.requeueFailedOcr(id, updatedAt);
  @override
  Future<void> updateCategory(
    int id,
    int categoryId, {
    required bool manual,
    DateTime? updatedAt,
  }) => _inner.updateCategory(id, categoryId, manual: manual, updatedAt: updatedAt);
  @override
  Future<void> updateDisplayName(
    int id,
    String? displayName, {
    required DateTime updatedAt,
  }) => _inner.updateDisplayName(id, displayName, updatedAt: updatedAt);
  @override
  Future<void> setFavorite(
    int id,
    bool favorite, {
    required DateTime updatedAt,
  }) =>
      _inner.setFavorite(id, favorite, updatedAt: updatedAt);
  @override
  Future<int> setFavoriteMany(
    List<int> ids,
    bool favorite, {
    required DateTime updatedAt,
  }) =>
      _inner.setFavoriteMany(ids, favorite, updatedAt: updatedAt);
  @override
  Future<int> updateCategoryMany(
    List<int> ids,
    int categoryId, {
    required DateTime updatedAt,
  }) =>
      _inner.updateCategoryMany(ids, categoryId, updatedAt: updatedAt);
  @override
  Future<void> updatePersonalNote(
    int id,
    String note, {
    required DateTime updatedAt,
  }) =>
      _inner.updatePersonalNote(id, note, updatedAt: updatedAt);
  @override
  Future<bool> markDeleting(int id, DateTime updatedAt) =>
      _inner.markDeleting(id, updatedAt);
  @override
  Future<void> removeRecord(int id) => _inner.removeRecord(id);
  @override
  Future<int> archiveBytesSum() => _inner.archiveBytesSum();
  @override
  Future<List<String>> allImagePaths() => _inner.allImagePaths();
}

void main() {
  group('Search snippets', () {
    test('highlights true literal matches in the original text', () {
      final SearchSnippet snippet = buildSearchSnippet(
        'Payment Successful\n  Reference   TEST-000001  ',
        normalizeText('test-000001'),
      );
      expect(snippet.text, contains('TEST-000001'));
      expect(snippet.highlights, hasLength(1));
      final SnippetHighlight h = snippet.highlights.single;
      expect(
        snippet.text.substring(h.start, h.end),
        'TEST-000001',
      );
    });

    test('collapses whitespace and maps accents and case', () {
      final SearchSnippet snippet = buildSearchSnippet(
        'Ünïcode   café   MAP',
        normalizeText('café map'),
      );
      expect(snippet.highlights, hasLength(1));
      final SnippetHighlight h = snippet.highlights.single;
      expect(snippet.text.substring(h.start, h.end), 'café   MAP');
    });

    test('treats % and _ as literal characters', () {
      final SearchSnippet percent = buildSearchSnippet('Discount 50% off', '%');
      expect(percent.highlights.single.start, 11);
      expect(
        buildSearchSnippet('plain text', '%').highlights,
        isEmpty,
      );
      final SearchSnippet underscore = buildSearchSnippet('file a_b name', '_');
      expect(
        underscore.text.substring(
          underscore.highlights.single.start,
          underscore.highlights.single.end,
        ),
        '_',
      );
    });

    test('shows multiple match highlights and truncation markers', () {
      final String long = '${'x ' * 100}meeting ${'y ' * 100}meeting end';
      final SearchSnippet snippet = buildSearchSnippet(long, 'meeting');
      expect(snippet.highlights.length, lessThanOrEqualTo(2));
      expect(snippet.truncatedStart || snippet.truncatedEnd, isTrue);
      for (final SnippetHighlight h in snippet.highlights) {
        expect(snippet.text.substring(h.start, h.end).toLowerCase(), 'meeting');
      }
    });

    test('non-ASCII letters keep accurate mapping', () {
      final SearchSnippet snippet = buildSearchSnippet(
        'İstanbul payment',
        'payment',
      );
      expect(snippet.highlights, hasLength(1));
      final SnippetHighlight h = snippet.highlights.single;
      expect(snippet.text.substring(h.start, h.end), 'payment');
    });

    test('no match in field shows unhighlighted context', () {
      final SearchSnippet snippet = buildSearchSnippet(
        'Some OCR text without the term',
        'zzz',
      );
      expect(snippet.highlights, isEmpty);
      expect(snippet.text, 'Some OCR text without the term');
    });
  });

  group('SearchViewModel', () {
    late FakeSettingsRepository settingsRepo;
    late SettingsController settings;

    setUp(() async {
      settingsRepo = FakeSettingsRepository();
      settings = SettingsController(settingsRepo);
      await settings.load();
    });

    test('literal %, _, case and numeric queries match correctly', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'one.png', ocrText: 'Discount 50% off', categoryId: Category.receiptsId),
          shot(id: 2, filename: 'two.png', ocrText: 'file a_b name'),
          shot(id: 3, filename: 'three.png', ocrText: 'file axb name'),
          shot(id: 4, filename: 'four.png', ocrText: 'Reference TEST-000001 paid'),
          shot(id: 5, filename: 'receipt_100.png', ocrText: 'no digits here'),
        ],
      );
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: const Duration(milliseconds: 15),
      );
      vm.setQuery('%');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vm.results.map((s) => s.id), <int>[1]);
      expect(vm.total, 1);

      vm.setQuery('_');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // Row 2 OCR text and row 5 filename both contain a literal underscore.
      expect(vm.results.map((s) => s.id), <int>[5, 2]);

      vm.setQuery('TEST-000001');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vm.results.map((s) => s.id), <int>[4]);

      vm.setQuery('100');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vm.results.map((s) => s.id), <int>[5]);

      vm.setQuery('  ');
      expect(vm.hasQuery, isFalse);
      expect(vm.results, isEmpty);
      vm.dispose();
    });

    test('category filter includes Others and combines with query', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, ocrText: 'payment one', categoryId: Category.receiptsId),
          shot(id: 2, ocrText: 'payment two', categoryId: Category.othersId),
        ],
      );
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      vm.setQuery('payment');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 2);
      await vm.selectCategory(Category.othersId);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((s) => s.id), <int>[2]);
      expect(vm.total, 1);
      await vm.selectCategory(Category.receiptsId);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((s) => s.id), <int>[1]);
      vm.dispose();
    });

    test('discards stale results when the query changes quickly', () async {
      final FakeScreenshotRepository inner = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, ocrText: 'alpha one'),
          shot(id: 2, ocrText: 'alphabet two'),
        ],
      );
      final _DelayedSearchRepository repo = _DelayedSearchRepository(inner);
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      vm.setQuery('alpha');
      await Future<void>.delayed(Duration.zero);
      expect(repo.gates.length, 1);
      vm.setQuery('alphabet');
      await Future<void>.delayed(Duration.zero);
      expect(repo.gates.length, 2);
      // Newer query resolves first.
      repo.gates[1].complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.normalizedQuery, 'alphabet');
      expect(vm.results.map((s) => s.id), <int>[2]);
      expect(vm.total, 1);
      // Older query resolves late and must not overwrite the newer results.
      repo.gates[0].complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((s) => s.id), <int>[2]);
      expect(vm.total, 1);
      vm.dispose();
    });

    test('pages 30 records and loads more with stable newest order', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: List<Screenshot>.generate(
          35,
          (i) => shot(id: i + 1, ocrText: 'common keyword'),
        ),
      );
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      vm.setQuery('common');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.length, 30);
      expect(vm.total, 35);
      expect(vm.hasMore, isTrue);
      expect(vm.results.first.id, 35);
      await vm.loadMore();
      expect(vm.results.length, 35);
      expect(vm.hasMore, isFalse);
      vm.dispose();
    });

    test('pending OCR count is exposed and failed text stays searchable', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, ocrText: 'retained receipt', status: OcrStatus.failed),
          shot(id: 2, status: OcrStatus.pending),
        ],
      );
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      vm.setQuery('retained');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((s) => s.id), <int>[1]);
      expect(vm.pendingOcr, 1);
      vm.dispose();
    });
  });

  group('Search UI', () {
    testWidgets('debounces typing, shows count and highlights true matches', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(
            id: 1,
            filename: 'receipt.png',
            categoryId: Category.receiptsId,
            ocrText: 'Reference TEST-000001\nPayment recorded',
          ),
          shot(id: 2, filename: 'other.png', ocrText: 'nothing here'),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchEmpty), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'test-000001');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Reference TEST-000001'), findsNothing);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('1 result'), findsOneWidget);
      expect(find.text('receipt.png'), findsOneWidget);
      expect(find.text('other.png'), findsNothing);

      // Highlight uses the approved cyan container and deep-space text.
      final Text rich = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan != null &&
              w.textSpan!.toPlainText().contains('TEST-000001'),
        ),
      );
      bool foundHighlight = false;
      rich.textSpan!.visitChildren((InlineSpan span) {
        if (span is TextSpan &&
            span.style?.backgroundColor == const Color(0xFF9EF1EF)) {
          expect(span.style?.color, const Color(0xFF19182B));
          foundHighlight = true;
        }
        return true;
      });
      expect(foundHighlight, isTrue);
    });

    testWidgets('empty results, clear action and retained state after details', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(
            id: 1,
            filename: 'receipt.png',
            categoryId: Category.receiptsId,
            ocrText: 'Transaction successful payment',
          ),
          shot(id: 2, filename: 'meme.png', categoryId: Category.gamingId, ocrText: 'POV meme'),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'zzz-no-match');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.noResultsHeadline), findsOneWidget);
      expect(find.text(AppStrings.noResultsHint), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'payment');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('receipt.png'), findsOneWidget);
      expect(find.text('meme.png'), findsNothing);

      // Category filter includes Others and can hide results.
      final Finder othersChip = find.widgetWithText(FilterChip, 'Others');
      await tester.ensureVisible(othersChip);
      await tester.pumpAndSettle();
      await tester.tap(othersChip);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.noResultsHeadline), findsOneWidget);
      final Finder allChip = find.widgetWithText(FilterChip, 'All');
      await tester.ensureVisible(allChip);
      await tester.pumpAndSettle();
      await tester.tap(allChip);
      await tester.pumpAndSettle();
      expect(find.text('receipt.png'), findsOneWidget);

      // Open details and return: query and results stay.
      await tester.tap(find.text('receipt.png'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.detailsTitle), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'payment'), findsOneWidget);
      expect(find.text('receipt.png'), findsOneWidget);

      // Switching tabs keeps the query too.
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'payment'), findsOneWidget);
      expect(find.text('receipt.png'), findsOneWidget);

      // Clear returns to guidance, not a false no-results state.
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchEmpty), findsOneWidget);
      expect(find.text(AppStrings.noResultsHeadline), findsNothing);
    });

    testWidgets('shows pending OCR note and loads more pages', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          ...List<Screenshot>.generate(
            32,
            (i) => shot(id: i + 1, ocrText: 'keyword item'),
          ),
          shot(id: 100, filename: 'pending.png', status: OcrStatus.pending),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchPendingNote), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'keyword');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('32 results'), findsOneWidget);
      for (int i = 0; i < 12 && find.text('Load more').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(find.text('Load more'), findsOneWidget);
      await tester.ensureVisible(find.text('Load more'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('Load more'), findsNothing);
    });
  });
}
