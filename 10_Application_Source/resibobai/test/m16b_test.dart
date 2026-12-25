import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/category_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/models/tag.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';
import 'package:resibobai/ui/settings/manage_tags_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(
  int id, {
  int categoryId = Category.othersId,
  String ocrText = '',
  bool favorite = false,
}) {
  final String name = 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 2, 1, 8, id),
    updatedAt: DateTime.utc(2026, 2, 1, 8, id),
    fileSizeBytes: 100,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
    isFavorite: favorite,
  );
}

void main() {
  group('Tag rules', () {
    test('validates required, limit, controls and unique key', () {
      expect(validateTagName('Warranty'), isNull);
      expect(validateTagName('   '), isNotNull);
      expect(validateTagName('a' * 30), isNull);
      expect(validateTagName('a' * 31), isNotNull);
      expect(validateTagName('bad\ttag'), isNotNull);
      expect(nameKeyFor('  School   Work '), 'school work');
    });
  });

  group('Tag repository', () {
    test('create, duplicate, attach idempotent, detach and limit', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1), _shot(2)],
      );
      final Tag warranty = await repo.createTag('  Warranty ');
      expect(warranty.name, 'Warranty');
      expect(
        () => repo.createTag('WARRANTY'),
        throwsA(isA<StateError>()),
      );
      await repo.attachTag(1, warranty.id);
      await repo.attachTag(1, warranty.id);
      expect((await repo.tagsForScreenshot(1)).length, 1);
      expect(await repo.countReady(tagId: warranty.id), 1);
      await repo.attachTag(2, warranty.id);
      expect(await repo.countReady(tagId: warranty.id), 2);
      await repo.detachTag(1, warranty.id);
      expect(await repo.tagsForScreenshot(1), isEmpty);
      expect((await repo.getById(1))!.originalFilename, 'shot_1.png');
      expect(await repo.countReady(tagId: warranty.id), 1);

      for (int i = 0; i < 20; i++) {
        final Tag t = await repo.createTag('tag $i');
        await repo.attachTag(1, t.id);
      }
      final Tag extra = await repo.createTag('extra');
      expect(
        () => repo.attachTag(1, extra.id),
        throwsA(isA<StateError>()),
      );
      expect((await repo.tagsForScreenshot(1)).length, 20);
    });

    test('rename is global; delete removes links only; screenshot delete cascades',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1), _shot(2)],
      );
      final Tag tag = await repo.createTag('Warranty');
      await repo.attachTag(1, tag.id);
      await repo.attachTag(2, tag.id);
      await repo.renameTag(tag.id, 'Receipt');
      expect(repo.rows.length, 2);
      expect((await repo.tagsForScreenshot(1)).single.name, 'Receipt');
      expect(
        await repo.countSearchReady(normalizedQuery: 'receipt'),
        2,
      );

      final List<TagCount> counts = await repo.tagCounts();
      expect(counts.single.count, 2);
      final int affected = await repo.deleteTag(tag.id);
      expect(affected, 2);
      expect(await repo.tags(), isEmpty);
      expect((await repo.getById(1))!.categoryId, Category.othersId);
      expect(await repo.tagsForScreenshot(1), isEmpty);
      expect(repo.rows.length, 2);

      final Tag second = await repo.createTag('Cycle');
      await repo.attachTag(1, second.id);
      await repo.markDeleting(1, DateTime.utc(2026, 2, 2));
      await repo.removeRecord(1);
      expect(await repo.tagsForScreenshot(1), isEmpty);
      expect((await repo.tagCounts()).single.count, 0);
    });

    test('search matches tags without duplicate rows and combines filters',
        () async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(settingsRepo);
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1, categoryId: Category.receiptsId, favorite: true),
          _shot(2, ocrText: 'tag text'),
        ],
      );
      final Tag warranty = await repo.createTag('Warranty');
      final Tag receipt = await repo.createTag('Receipt');
      await repo.attachTag(1, warranty.id);
      await repo.attachTag(1, receipt.id);
      await repo.attachTag(2, receipt.id);

      // "receipt" matches row 1 through two tags but must appear once, plus
      // row 2 OCR text.
      final List<Screenshot> rows = await repo.searchReady(
        normalizedQuery: 'receipt',
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(rows.map((s) => s.id).toSet(), <int>{1, 2});
      expect(rows.length, 2);
      expect(rows.firstWhere((s) => s.id == 1).matchedTagName, 'Receipt');
      expect(
        await repo.countSearchReady(normalizedQuery: 'receipt'),
        2,
      );
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'receipt',
          categoryId: Category.receiptsId,
          favoritesOnly: true,
        ),
        1,
      );
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'warranty',
          tagId: warranty.id,
        ),
        1,
      );
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'warranty',
          tagId: receipt.id,
        ),
        1,
      );
      final List<Screenshot> filtered = await repo.readyScreenshots(
        tagId: receipt.id,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(filtered.length, 2);

      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      vm.setQuery('receipt');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 2);
      await vm.selectTag(warranty.id);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((s) => s.id), <int>[1]);
      await vm.selectTag(null);
      vm.clearQuery();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.showsResults, isFalse);

      final LibraryViewModel library = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await library.selectTag(receipt.id);
      expect(library.total, 2);
      await library.selectTag(warranty.id);
      expect(library.total, 1);
      vm.dispose();
      library.dispose();
    });
  });

  group('Tag UI', () {
    testWidgets('details adds tags, creates a tag and detaches a chip', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1, ocrText: 'Total 10')],
      );
      await repo.createTag('Warranty');
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(AppStrings.addTags),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(AppStrings.noTagsYet), findsOneWidget);
      await tester.tap(find.text(AppStrings.addTags));
      await tester.pumpAndSettle();
      expect(find.text('Warranty'), findsOneWidget);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Warranty'));
      await tester.pumpAndSettle();
      expect((await repo.tagsForScreenshot(1)).single.name, 'Warranty');

      // Create a new tag from the sheet and attach it.
      await tester.tap(find.text(AppStrings.newTag));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'School');
      await tester.tap(find.text(AppStrings.create));
      await tester.pumpAndSettle();
      expect((await repo.tagsForScreenshot(1)).map((t) => t.name),
          <String>['School', 'Warranty']);
      await tester.tap(find.text(AppStrings.close));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Warranty'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Warranty'), findsOneWidget);
      expect(find.text('School'), findsOneWidget);
      await tester.tap(
        find.byTooltip('Remove Warranty'),
      );
      await tester.pumpAndSettle();
      expect((await repo.tagsForScreenshot(1)).single.name, 'School');
    });

    testWidgets('manage tags adds, renames and deletes with count', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1)],
      );
      final Tag tag = await repo.createTag('Warranty');
      await repo.attachTag(1, tag.id);
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ManageTagsScreen(dependencies: deps),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Warranty'), findsOneWidget);

      await tester.tap(find.text(AppStrings.newTag));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'School');
      await tester.tap(find.text(AppStrings.create));
      await tester.pumpAndSettle();
      expect(find.text('School'), findsOneWidget);
      expect(find.text(AppStrings.tagCreated), findsOneWidget);

      final Finder warrantyTile = find.ancestor(
        of: find.text('Warranty'),
        matching: find.byType(ListTile),
      );
      await tester.tap(
        find.descendant(
          of: warrantyTile,
          matching: find.byTooltip(AppStrings.renameTag),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Receipt');
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text('Receipt'), findsOneWidget);
      expect((await repo.tagsForScreenshot(1)).single.name, 'Receipt');

      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Receipt'),
            matching: find.byType(ListTile),
          ),
          matching: find.byTooltip(AppStrings.deleteTagTitle),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.deleteTagTitle), findsWidgets);
      expect(
        find.textContaining('linked to 1 screenshot'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.delete));
      await tester.pumpAndSettle();
      expect(find.text('Receipt'), findsNothing);
      expect(repo.rows.length, 1);
      expect(await repo.tagsForScreenshot(1), isEmpty);
    });

    testWidgets('search result shows Tag match label', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1)],
      );
      final Tag tag = await repo.createTag('Warranty');
      await repo.attachTag(1, tag.id);
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'warranty');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('1 result'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Card),
          matching: find.text(AppStrings.tagMatch),
        ),
        findsOneWidget,
      );
      expect(find.text(AppStrings.favoriteIndicator), findsNothing);
    });
  });
}
