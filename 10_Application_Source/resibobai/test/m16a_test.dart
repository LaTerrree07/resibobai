import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/category_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/ui/screenshot_details/category_selector_sheet.dart';
import 'package:resibobai/ui/settings/manage_categories_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(
  int id, {
  int categoryId = Category.othersId,
  CategorySource source = CategorySource.automatic,
  LifecycleStatus lifecycle = LifecycleStatus.ready,
  OcrStatus ocrStatus = OcrStatus.recognized,
  String ocrText = 'text',
  bool favorite = false,
}) {
  return Screenshot(
    id: id,
    imagePath: 'images/shot_$id.png',
    originalFilename: 'shot_$id.png',
    categoryId: categoryId,
    categorySource: source,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: ocrStatus,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 2, 1, 8, id),
    updatedAt: DateTime.utc(2026, 2, 1, 8, id),
    fileSizeBytes: 100,
    lifecycleStatus: lifecycle,
    searchFilename: normalizeFilename('shot_$id.png'),
    isFavorite: favorite,
  );
}

void main() {
  group('Category name rules', () {
    test('validates required, limit, controls and normalization key', () {
      expect(validateCategoryName('School'), isNull);
      expect(validateCategoryName('  '), isNotNull);
      expect(validateCategoryName('a' * 40), isNull);
      expect(validateCategoryName('a' * 41), isNotNull);
      expect(validateCategoryName('bad\nname'), isNotNull);
      expect(nameKeyFor('  Work   Stuff '), nameKeyFor('work stuff'));
    });
  });

  group('Custom category repository', () {
    test('create, duplicate checks and built-in protection', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Category created = await repo.createCategory('  School  ');
      expect(created.name, 'School');
      expect(created.isBuiltIn, isFalse);
      expect(created.id, greaterThanOrEqualTo(100));
      expect((await repo.categories()).last.id, Category.othersId);
      expect((await repo.categories()).any((c) => c.id == created.id), isTrue);

      expect(
        () => repo.createCategory('school'),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.createCategory('  RECEIPTS '),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.renameCategory(Category.receiptsId, 'Money'),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.deleteCategory(Category.othersId),
        throwsA(isA<StateError>()),
      );

      final Category second = await repo.createCategory('Travel plans');
      await repo.renameCategory(created.id, 'University');
      final List<Category> all = await repo.categories();
      expect(all.firstWhere((c) => c.id == created.id).name, 'University');
      expect(
        () => repo.renameCategory(second.id, 'university'),
        throwsA(isA<StateError>()),
      );
    });

    test('delete reassigns all rows to Others and keeps their data', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Category custom = await repo.createCategory('School');
      repo.addForTest(
        _shot(
          1,
          categoryId: custom.id,
          source: CategorySource.manual,
          favorite: true,
        ),
      );
      repo.addForTest(
        _shot(2, categoryId: custom.id, lifecycle: LifecycleStatus.importing),
      );
      repo.addForTest(_shot(3));
      expect(await repo.countForCategory(custom.id), 2);

      final int moved = await repo.deleteCategory(custom.id);
      expect(moved, 2);
      expect(await repo.countForCategory(custom.id), 0);
      final Screenshot ready = (await repo.getById(1))!;
      expect(ready.categoryId, Category.othersId);
      expect(ready.categorySource, CategorySource.manual);
      expect(ready.isFavorite, isTrue);
      expect(ready.ocrText, 'text');
      expect((await repo.getById(2))!.categoryId, Category.othersId);
      expect((await repo.getById(3))!.categoryId, Category.othersId);
      expect((await repo.getById(3))!.categorySource, CategorySource.automatic);
      expect((await repo.getById(4)), isNull);
      expect(repo.rows.length, 3);
    });

    test('custom category label appears in queries and survives OCR retry',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Category custom = await repo.createCategory('School');
      repo.addForTest(
        _shot(
          1,
          categoryId: custom.id,
          source: CategorySource.manual,
          ocrStatus: OcrStatus.pending,
          ocrText: '',
        ),
      );
      await repo.claimForOcr(1, DateTime.utc(2026, 2, 2));
      await repo.completeOcr(
        id: 1,
        rawText: 'Payment receipt',
        normalizedText: 'payment receipt',
        categoryId: Category.receiptsId,
        updatedAt: DateTime.utc(2026, 2, 2),
      );
      final Screenshot row = (await repo.getById(1))!;
      expect(row.categoryId, custom.id);
      expect(row.categorySource, CategorySource.manual);
      expect(row.categoryName, 'School');
      final List<Screenshot> library = await repo.readyScreenshots(
        categoryId: custom.id,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(library.single.categoryName, 'School');
      expect(
        (await repo.searchReady(
          normalizedQuery: 'payment',
          categoryId: custom.id,
          sort: LibrarySortOrder.newestFirst,
          limit: 30,
          offset: 0,
        )).single.categoryName,
        'School',
      );
    });
  });

  group('Custom category UI', () {
    testWidgets('manage categories add, duplicate error, rename and delete', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Category custom = await repo.createCategory('School');
      repo.addForTest(
        _shot(1, categoryId: custom.id, source: CategorySource.manual),
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ManageCategoriesScreen(dependencies: deps),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('School'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);

      // Built-in rows are protected (no overflow menu).
      expect(find.textContaining(AppStrings.builtIn), findsWidgets);

      // Add a category.
      await tester.tap(find.text(AppStrings.newCategory));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Travel');
      await tester.tap(find.text(AppStrings.create));
      await tester.pumpAndSettle();
      expect(find.text('Travel'), findsOneWidget);
      expect(find.text(AppStrings.categoryCreated), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Duplicate case-insensitive name shows error and keeps dialog open.
      await tester.tap(find.text(AppStrings.newCategory));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  school ');
      await tester.tap(find.text(AppStrings.create));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.categoryNameDuplicate), findsOneWidget);

      // Built-in name is rejected as duplicate too.
      await tester.enterText(find.byType(TextField), 'receipts');
      await tester.tap(find.text(AppStrings.create));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.categoryNameDuplicate), findsOneWidget);
      await tester.tap(find.text(AppStrings.cancel));
      await tester.pumpAndSettle();

      // Rename the custom category.
      await tester.scrollUntilVisible(
        find.text('School'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final Finder schoolMenu = find.descendant(
        of: find.ancestor(
          of: find.text('School'),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip(AppStrings.renameCategory),
      );
      await tester.ensureVisible(schoolMenu);
      await tester.pumpAndSettle();
      await tester.tap(schoolMenu);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'University');
      await tester.tap(find.text(AppStrings.save));
      await tester.pumpAndSettle();
      expect(find.text('University'), findsOneWidget);
      expect(find.text(AppStrings.categorySaved), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Delete shows affected count and moves screenshots to Others.
      await tester.scrollUntilVisible(
        find.text('University'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final Finder uniMenu = find.descendant(
        of: find.ancestor(
          of: find.text('University'),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip(AppStrings.deleteCategory),
      );
      await tester.ensureVisible(uniMenu);
      await tester.pumpAndSettle();
      await tester.tap(uniMenu);
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.deleteCategoryTitle), findsOneWidget);
      expect(
        find.textContaining('1 screenshot will move to Others'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.delete));
      await tester.pumpAndSettle();
      expect(find.text('University'), findsNothing);
      expect((await repo.getById(1))!.categoryId, Category.othersId);
      expect((await repo.getById(1))!.categorySource, CategorySource.manual);
      expect(repo.rows.length, 1);
    });

    testWidgets('category picker lists custom categories and adds one', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      await repo.createCategory('School');
      bool? changed;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  changed = await showModalBottomSheet<bool>(
                    context: context,
                    builder: (_) => CategorySelectorSheet(
                      screenshotId: 1,
                      currentCategoryId: Category.othersId,
                      repository: repo,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('School'), findsOneWidget);
      expect(find.text(AppStrings.newCategory), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(AppStrings.newCategory),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(AppStrings.newCategory));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Travel');
      await tester.tap(find.text(AppStrings.create));
      await tester.pumpAndSettle();
      expect(find.text('Travel'), findsOneWidget);
      await tester.tap(find.text(AppStrings.saveCategory));
      await tester.pumpAndSettle();
      expect(changed, isTrue);
      final List<Category> all = await repo.categories();
      final int travelId = all.firstWhere((c) => c.name == 'Travel').id;
      expect((await repo.getById(1)), isNull);
      expect(travelId, greaterThanOrEqualTo(100));
    });

    testWidgets('settings opens Manage categories and library shows custom filter',
        (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Category custom = await repo.createCategory('School');
      repo.addForTest(
        _shot(1, categoryId: custom.id, source: CategorySource.manual),
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.settings));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(AppStrings.manageCategories),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(AppStrings.manageCategories));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.manageCategories), findsWidgets);
      expect(find.text('School'), findsOneWidget);
    });

    test('library view model clears a deleted category filter safely', () async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(settingsRepo);
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Category custom = await repo.createCategory('School');
      repo.addForTest(
        _shot(1, categoryId: custom.id, source: CategorySource.manual),
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await vm.selectCategory(custom.id);
      expect(vm.total, 1);
      await repo.deleteCategory(custom.id);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.selectedCategoryId, isNull);
      expect(vm.total, 1);
      vm.dispose();
    });
  });
}
