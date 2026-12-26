import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/home_view_model.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/ui/image_viewer/image_viewer_screen.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot shot({
  required int id,
  String? filename,
  int categoryId = Category.othersId,
  CategorySource source = CategorySource.automatic,
  String ocrText = '',
  String searchText = '',
  OcrStatus status = OcrStatus.recognized,
  DateTime? importedAt,
  int size = 100,
  LifecycleStatus lifecycle = LifecycleStatus.ready,
}) {
  final String name = filename ?? 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: source,
    ocrText: ocrText,
    searchText: searchText.isEmpty ? normalizeText(ocrText) : searchText,
    ocrStatus: status,
    ocrErrorCode: status == OcrStatus.failed ? 'ocr_failed' : null,
    ocrAttempts: 1,
    importedAt: importedAt ?? DateTime.utc(2026, 1, 1, 0, id),
    updatedAt: importedAt ?? DateTime.utc(2026, 1, 1, 0, id),
    fileSizeBytes: size,
    lifecycleStatus: lifecycle,
    searchFilename: normalizeFilename(name),
  );
}

void main() {
  group('HomeViewModel', () {
    test('exposes real counts, recent items and category counts', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, categoryId: Category.receiptsId, status: OcrStatus.recognized),
          shot(id: 2, categoryId: Category.chatsId, status: OcrStatus.pending),
          shot(id: 3, categoryId: Category.othersId, status: OcrStatus.failed),
          shot(id: 4, categoryId: Category.notesId, status: OcrStatus.noText),
          shot(id: 5, lifecycle: LifecycleStatus.importing),
        ],
      );
      final HomeViewModel vm = HomeViewModel(repo);
      await vm.refresh();
      expect(vm.counts.total, 4);
      expect(vm.counts.recognized, 1);
      expect(vm.counts.pending, 1);
      expect(vm.counts.failed, 1);
      expect(vm.counts.noText, 1);
      expect(vm.recent.length, 4);
      expect(vm.recent.first.id, 4);
      expect(vm.countForCategory(Category.receiptsId), 1);
      expect(vm.countForCategory(Category.gamingId), 0);
      vm.dispose();
    });

    test('limits recent items to six and refreshes on repository change', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: List<Screenshot>.generate(
          8,
          (i) => shot(id: i + 1),
        ),
      );
      final HomeViewModel vm = HomeViewModel(repo);
      await vm.refresh();
      expect(vm.recent.length, HomeViewModel.recentLimit);
      expect(vm.recent.first.id, 8);
      await repo.updateCategory(8, Category.gamingId, manual: true);
      await Future<void>.delayed(Duration.zero);
      await vm.refresh();
      expect(vm.countForCategory(Category.gamingId), 1);
      vm.dispose();
    });
  });

  group('LibraryViewModel', () {
    late FakeSettingsRepository settingsRepo;
    late SettingsController settings;

    setUp(() async {
      settingsRepo = FakeSettingsRepository();
      settings = SettingsController(settingsRepo);
      await settings.load();
    });

    test('pages 30 records and loads more', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: List<Screenshot>.generate(35, (i) => shot(id: i + 1)),
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await vm.refresh();
      expect(vm.items.length, 30);
      expect(vm.total, 35);
      expect(vm.hasMore, isTrue);
      await vm.loadMore();
      expect(vm.items.length, 35);
      expect(vm.hasMore, isFalse);
      vm.dispose();
    });

    test('sorts newest/oldest with stable id tie-break', () async {
      final DateTime same = DateTime.utc(2026, 2, 1);
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, importedAt: same),
          shot(id: 3, importedAt: same),
          shot(id: 2, importedAt: same),
        ],
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await vm.refresh();
      expect(vm.items.map((s) => s.id).toList(), <int>[3, 2, 1]);
      await vm.setSortOrder(LibrarySortOrder.oldestFirst);
      await Future<void>.delayed(Duration.zero);
      await vm.refresh();
      expect(vm.items.map((s) => s.id).toList(), <int>[1, 2, 3]);
      expect(settingsRepo.values[AppStrings.keyLibrarySortOrder], 'oldest_first');
      vm.dispose();
    });

    test('filters categories including Others', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, categoryId: Category.receiptsId),
          shot(id: 2, categoryId: Category.othersId),
          shot(id: 3, categoryId: Category.gamingId),
        ],
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await vm.refresh();
      expect(vm.total, 3);
      expect(vm.allTotal, 3);
      await vm.selectCategory(Category.othersId);
      expect(vm.items.single.id, 2);
      expect(vm.total, 1);
      expect(vm.allTotal, 3);
      await vm.selectCategory(Category.chatsId);
      expect(vm.items, isEmpty);
      expect(vm.total, 0);
      vm.dispose();
    });

    test('view mode toggle persists grid/list setting', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await vm.refresh();
      expect(vm.viewMode, LibraryViewMode.grid);
      await vm.toggleViewMode();
      expect(vm.viewMode, LibraryViewMode.list);
      expect(settingsRepo.values[AppStrings.keyLibraryViewMode], 'list');
      vm.dispose();
    });
  });

  group('Library and details UI', () {
    Widget wrap(Widget child) => MaterialApp(home: child);

    testWidgets('Home shows real archive and OCR counts', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'receipt_one.png', categoryId: Category.receiptsId, status: OcrStatus.recognized),
          shot(id: 2, filename: 'chat.png', categoryId: Category.chatsId, status: OcrStatus.pending),
          shot(id: 3, filename: 'failed.png', categoryId: Category.othersId, status: OcrStatus.failed),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      expect(find.text('3 screenshots in your archive'), findsOneWidget);
      expect(
        find.text(
          'Text recognized: 1 · No readable text: 0 · Waiting: 1 · Failed: 1',
        ),
        findsOneWidget,
      );
      expect(find.text('receipt_one.png'), findsOneWidget);
      expect(find.text('Receipts (1)'), findsOneWidget);
      expect(find.text('Chats (1)'), findsOneWidget);
      expect(find.text('Gaming (0)'), findsOneWidget);
    });

    testWidgets('Home category shortcut opens filtered Library', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'receipt.png', categoryId: Category.receiptsId),
          shot(id: 2, filename: 'chat.png', categoryId: Category.chatsId),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Receipts (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Receipts (1)'));
      await tester.pumpAndSettle();
      expect(find.text('receipt.png'), findsNamed(1));
      expect(find.text('chat.png'), findsNothing);
      expect(find.text('1 screenshots'), findsOneWidget);
    });

    testWidgets('Library filters, sorts, toggles view and opens details', (tester) async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository(
        <String, String>{AppStrings.keyOnboardingCompleted: 'true'},
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'first.png', categoryId: Category.notesId, status: OcrStatus.recognized, ocrText: 'Hello notes'),
          shot(id: 2, filename: 'second.png', categoryId: Category.othersId, status: OcrStatus.noText),
        ],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        settingsRepository: settingsRepo,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('2 screenshots'), findsOneWidget);
      expect(find.text('first.png'), findsOneWidget);
      expect(find.text('second.png'), findsOneWidget);

      // Grid/list toggle persists.
      await tester.tap(find.byTooltip(AppStrings.listView));
      await tester.pumpAndSettle();
      expect(settingsRepo.values[AppStrings.keyLibraryViewMode], 'list');
      expect(find.byTooltip(AppStrings.gridView), findsOneWidget);

      // Category filter includes Others, chosen in the filter sheet.
      await tester.tap(
        find.byKey(const ValueKey<String>('library-filter-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-category-row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-category-6')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text('second.png'), findsOneWidget);
      expect(find.text('first.png'), findsNothing);
      expect(find.text('1 screenshots'), findsOneWidget);

      // Empty category state.
      await tester.tap(
        find.byKey(const ValueKey<String>('library-filter-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-category-row')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-category-8')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.emptyCategory), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, AppStrings.allCategories));
      await tester.pumpAndSettle();

      // Sort oldest first persists and reorders.
      await tester.tap(find.byTooltip(AppStrings.sortBy));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.sortOldest).last);
      await tester.pumpAndSettle();
      expect(settingsRepo.values[AppStrings.keyLibrarySortOrder], 'oldest_first');

      // Open details and return; tab and filter stay.
      await tester.tap(find.text('first.png'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.detailsTitle), findsOneWidget);
      expect(find.text('Notes'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Hello notes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Hello notes'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('2 screenshots'), findsOneWidget);
    });

    testWidgets('Details shows missing-image fallback and returns', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'missing.png', categoryId: Category.notesId),
        ],
      );
      final Directory temp = Directory.systemTemp.createTempSync('resibobai_m06_');
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('missing.png'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.imageUnavailable), findsWidgets);
      expect(find.text(AppStrings.backToLibrary), findsOneWidget);
      await tester.tap(find.text(AppStrings.backToLibrary));
      await tester.pumpAndSettle();
      expect(find.text('1 screenshots'), findsOneWidget);
    });

    testWidgets('Details shows pending, no-text and failed OCR states', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'pending.png', status: OcrStatus.pending),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        wrap(
          DetailsScreen(dependencies: deps, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.ocrPending), findsWidgets);

      await repo.markReady(1, 100, DateTime.utc(2026, 1, 1));
      repo.addForTest(shot(id: 2, filename: 'notext.png', status: OcrStatus.noText));
      await tester.pumpWidget(
        wrap(
          DetailsScreen(
            key: const ValueKey('noText'),
            dependencies: deps,
            screenshotId: 2,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(AppStrings.noReadableTextHint),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.noReadableTextHint), findsOneWidget);

      repo.addForTest(
        shot(
          id: 3,
          filename: 'failed.png',
          status: OcrStatus.failed,
          ocrText: 'Old text stays',
        ),
      );
      await tester.pumpWidget(
        wrap(
          DetailsScreen(
            key: const ValueKey('failed'),
            dependencies: deps,
            screenshotId: 3,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(AppStrings.ocrError),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.ocrError), findsOneWidget);
      expect(find.text('Old text stays'), findsOneWidget);
    });

    testWidgets('Category sheet saves a manual category', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'cat.png', categoryId: Category.othersId),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        wrap(DetailsScreen(dependencies: deps, screenshotId: 1)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.changeCategory));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.saveCategory), findsOneWidget);
      await tester.tap(find.text('Receipts').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.saveCategory));
      await tester.pumpAndSettle();
      final Screenshot? updated = await repo.getById(1);
      expect(updated!.categoryId, Category.receiptsId);
      expect(updated.categorySource, CategorySource.manual);
      expect(find.text('Receipts'), findsWidgets);
    });

    testWidgets('Viewer opens with InteractiveViewer', (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          shot(id: 1, filename: 'view.png'),
        ],
      );
      final Directory temp = Directory.systemTemp.createTempSync('resibobai_view_');
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      final File png = File(storage.absolutePathFor('images/view.png'));
      png.parent.createSync(recursive: true);
      png.writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
      );
      await tester.pumpWidget(
        wrap(DetailsScreen(dependencies: deps, screenshotId: 1)),
      );
      await tester.pumpAndSettle();
      expect(png.existsSync(), isTrue);
      expect(storage.existsSync('images/view.png'), isTrue);
      expect(repo.rows.single.lifecycleStatus, LifecycleStatus.ready);
      expect(find.text('view.png'), findsWidgets);
      final Finder openImage = find.byKey(
        const ValueKey<String>('open-image'),
      );
      expect(openImage, findsOneWidget);
      await tester.ensureVisible(openImage);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(openImage, warnIfMissed: false);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ImageViewerScreen), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });
  });
}

Matcher findsNamed(int count) => findsNWidgets(count);
