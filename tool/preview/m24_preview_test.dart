// Host-only synthetic preview generator for M24.
// Run with:
//   flutter test --update-goldens tool/preview/m24_preview_test.dart
// The output folder is selected with M24_PREVIEW_DIR (default: before).
// This file is outside test/ and is not part of the normal test suite.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/app_dependencies.dart';
import 'package:resibobai/app/import_controller.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/repositories/picker_port.dart';
import 'package:resibobai/data/repositories/settings_repository.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/batch_actions_service.dart';
import 'package:resibobai/data/services/deletion_service.dart';
import 'package:resibobai/data/services/import_service.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import '../../test/support/fake_repository.dart';
import '../../test/support/fake_search_history.dart';

class _EmptyPicker implements ImagePickerPort {
  @override
  Future<List<PickedImage>> pickImages() async => const <PickedImage>[];

  @override
  Future<List<PickedImage>> retrieveLostImages() async =>
      const <PickedImage>[];
}

class _FakeSettings implements SettingsRepository {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> getValue(String key) async => values[key];

  @override
  Future<void> setValue(String key, String value) async {
    values[key] = value;
  }
}

Future<void> _loadFonts() async {
  final FontLoader manrope = FontLoader('Manrope');
  manrope.addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf'));
  await manrope.load();

  try {
    final String exe = Platform.resolvedExecutable.replaceAll('\\', '/');
    final int cache = exe.indexOf('/bin/cache/');
    if (cache > 0) {
      final String root = exe.substring(0, cache);
      final File icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (icons.existsSync()) {
        final FontLoader loader = FontLoader('MaterialIcons');
        loader.addFont(
          Future<ByteData>.value(
            ByteData.sublistView(icons.readAsBytesSync()),
          ),
        );
        await loader.load();
      }
    }
  } catch (_) {
    // Icons fall back to empty boxes; previews still render layout.
  }
}

String _fixture(String name) {
  final String dir = Platform.environment['M24_FIXTURES'] ?? '';
  return '$dir${Platform.pathSeparator}$name';
}

Screenshot _shot({
  required int id,
  required String filename,
  required String title,
  int categoryId = Category.othersId,
  String ocrText = '',
  String? note,
  bool favorite = false,
  int? folderId,
  OcrStatus status = OcrStatus.recognized,
  DateTime? importedAt,
}) {
  return Screenshot(
    id: id,
    imagePath: filename,
    originalFilename: filename,
    displayName: title,
    categoryId: categoryId,
    categorySource: CategorySource.automatic,
    folderId: folderId,
    ocrText: ocrText,
    searchText: ocrText.toLowerCase(),
    personalNote: note ?? '',
    searchNote: (note ?? '').toLowerCase(),
    ocrStatus: status,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: importedAt ?? DateTime.utc(2026, 12, id),
    updatedAt: importedAt ?? DateTime.utc(2026, 12, id),
    fileSizeBytes: 420000,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(filename),
    searchDisplayName: (title).toLowerCase(),
    isFavorite: favorite,
  );
}

Future<AppDependencies> _deps(FakeScreenshotRepository repo) async {
  final SettingsController settings = SettingsController(_FakeSettings());
  await settings.load();
  await settings.completeOnboarding();
  final String root = Directory.systemTemp
      .createTempSync('resibobai_preview_')
      .path;
  final Directory images = Directory('$root/images')..createSync(recursive: true);
  for (final String name in <String>['receipt.jpg', 'chat.jpg']) {
    final File source = File(_fixture(name));
    if (source.existsSync()) {
      source.copySync('${images.path}/$name');
    }
  }
  final ArchiveStorageService storage = ArchiveStorageService(rootPath: root);
  final FakeSearchHistoryRepository history = FakeSearchHistoryRepository();
  final ScreenshotDeletionService deletion = ScreenshotDeletionService(
    repository: repo,
    storage: storage,
  );
  return AppDependencies(
    settings: settings,
    screenshots: repo,
    storage: storage,
    importController: ImportController(
      service: ImportService(
        repository: repo,
        storage: storage,
        picker: _EmptyPicker(),
      ),
    ),
    batchActions: BatchActionsService(
      repository: repo,
      storage: storage,
      deletionService: deletion,
      sharePort: null,
    ),
    deletionService: deletion,
    searchHistory: history,
  );
}

Future<FakeScreenshotRepository> _seedRepo() async {
  final FakeScreenshotRepository repo = FakeScreenshotRepository();
  final folder = await repo.createFolder(name: 'Receipts 2026');
  await repo.createFolder(name: 'School', parentId: folder.id);
  await repo.createFolder(name: 'Work');
  repo.addForTest(
    _shot(
      id: 1,
      filename: 'images/receipt.jpg',
      title: 'Grocery receipt',
      categoryId: Category.receiptsId,
      ocrText:
          'SARI-SARI STORE\nTotal: PHP 1,245.00\nPaid via GCash\nThank you!',
      note: 'Weekly groceries for the family.',
      favorite: true,
      folderId: folder.id,
    ),
  );
  repo.addForTest(
    _shot(
      id: 2,
      filename: 'images/chat.jpg',
      title: 'Delivery update chat',
      categoryId: Category.chatsId,
      ocrText: 'Message delivered\nYour order is on the way.',
      folderId: folder.id,
    ),
  );
  repo.addForTest(
    _shot(
      id: 3,
      filename: 'images/missing_sample.png',
      title: 'Electric bill notice',
      categoryId: Category.receiptsId,
      ocrText: 'Billing statement\nDue date: December 28',
      status: OcrStatus.pending,
    ),
  );
  repo.addForTest(
    _shot(
      id: 4,
      filename: 'images/missing_notes.png',
      title: 'Class schedule',
      categoryId: Category.workStudyId,
      ocrText: 'MWF 9:00 AM\nRoom 204\nFinal project due Friday',
      favorite: true,
    ),
  );
  return repo;
}

Future<void> _warmImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final Element e in find.byType(Image).evaluate()) {
      final Image w = e.widget as Image;
      ImageProvider provider = w.image;
      if (provider is ResizeImage) provider = provider.imageProvider;
      if (provider is FileImage && !provider.file.existsSync()) continue;
      try {
        await precacheImage(provider, e).timeout(const Duration(seconds: 2));
      } catch (_) {
        // Ignore images that cannot be decoded in the test environment.
      }
    }
  });
  await tester.pumpAndSettle();
}

Future<void> _pumpApp(
  WidgetTester tester,
  AppDependencies deps, {
  required Size logicalSize,
  required double dpr,
}) async {
  tester.view.physicalSize = logicalSize * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pumpAndSettle();
  await _warmImages(tester);
}

String _previewRoot() {
  final String dir = Platform.environment['M24_PREVIEW_DIR'] ?? 'before';
  return '../../archive/07_Testing_and_QA/TEST_REPORTS/M24_PREVIEWS/$dir';
}

Future<void> _capture(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('${_previewRoot()}/$name.png'),
  );
}

void main() {
  setUpAll(_loadFonts);

  const Size phone = Size(412, 892);
  const double dpr = 2;

  testWidgets('home light', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    await _pumpApp(tester, deps, logicalSize: phone, dpr: dpr);
    await _capture(tester, 'home_light');
  });

  testWidgets('library light', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    await _pumpApp(tester, deps, logicalSize: phone, dpr: dpr);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await _capture(tester, 'library_light');
  });

  testWidgets('folders light', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    await _pumpApp(tester, deps, logicalSize: phone, dpr: dpr);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('library-view-folders')),
    );
    await tester.pumpAndSettle();
    await _capture(tester, 'folders_light');
  });

  testWidgets('search light', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    await _pumpApp(tester, deps, logicalSize: phone, dpr: dpr);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'total');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await _capture(tester, 'search_light');
  });

  testWidgets('details light', (WidgetTester tester) async {
    final FakeScreenshotRepository repo = await _seedRepo();
    final deps = await _deps(repo);
    tester.view.physicalSize = phone * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: DetailsScreen(dependencies: deps, screenshotId: 1),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pumpAndSettle();
    await _warmImages(tester);
    await _capture(tester, 'details_light');
  });

  testWidgets('filter sheet light', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    await _pumpApp(tester, deps, logicalSize: phone, dpr: dpr);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('library-filter-button')),
    );
    await tester.pumpAndSettle();
    await _capture(tester, 'filter_light');
  });

  testWidgets('settings light', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    await _pumpApp(tester, deps, logicalSize: phone, dpr: dpr);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    await _capture(tester, 'settings_light');
  });

  testWidgets('library dark', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    tester.view.physicalSize = phone * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final FakeScreenshotRepository repo = await _seedRepo();
    final AppDependencies darkDeps = await _deps(repo);
    await darkDeps.settings.setThemeMode(ThemeMode.dark);
    await tester.pumpWidget(ResiboBaiApp(dependencies: darkDeps));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await _capture(tester, 'library_dark');
    expect(deps, isNotNull);
  });

  testWidgets('home dark', (WidgetTester tester) async {
    final deps = await _deps(await _seedRepo());
    tester.view.physicalSize = phone * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await deps.settings.setThemeMode(ThemeMode.dark);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await _capture(tester, 'home_dark');
  });
}
