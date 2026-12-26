import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/import_controller.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/import_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/repositories/picker_port.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/batch_actions_service.dart';
import 'package:resibobai/data/services/deletion_service.dart';
import 'package:resibobai/data/services/image_validator.dart';
import 'package:resibobai/data/services/import_service.dart';
import 'package:resibobai/ui/core/widgets/folder_picker_sheet.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

// 1x1 PNG.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

Uint8List _pngWith(int marker) =>
    Uint8List.fromList(<int>[..._png, marker, marker, marker]);

class _SkipDecodeValidator extends ImageValidator {
  const _SkipDecodeValidator();
  @override
  Future<bool> isReadableImage(Uint8List bytes) async => bytes.length > 20;
}

class _QueuedPicker implements ImagePickerPort {
  _QueuedPicker(this.batches);
  final List<List<PickedImage>> batches;
  int _index = 0;

  @override
  Future<List<PickedImage>> pickImages() async =>
      _index < batches.length ? batches[_index++] : const <PickedImage>[];

  @override
  Future<List<PickedImage>> retrieveLostImages() async =>
      const <PickedImage>[];
}

Directory _tempDir() {
  final Directory dir = Directory.systemTemp.createTempSync('resibobai_m21d_');
  addTearDown(() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {
      // Best-effort temp cleanup.
    }
  });
  return dir;
}

File _writeSource(Directory dir, String name, List<int> bytes) {
  final File file = File('${dir.path}${Platform.pathSeparator}$name');
  file.writeAsBytesSync(bytes);
  return file;
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (int i = 0; i < 200; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
    if (finder.evaluate().isNotEmpty) return;
  }
}

Screenshot _shot(
  int id, {
  int? folderId,
  int categoryId = 6,
  bool favorite = false,
  String text = 'synthetic',
  String? filename,
}) {
  final String name = filename ?? 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: categoryId,
    categorySource: CategorySource.manual,
    folderId: folderId,
    ocrText: text,
    searchText: normalizeText(text),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    isFavorite: favorite,
    importedAt: DateTime.utc(2026, 5, 1, 8, id),
    updatedAt: DateTime.utc(2026, 5, 1, 8, id),
    fileSizeBytes: 128,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
  );
}

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  group('M21-D import destination', () {
    test('import into a folder, Unfiled default and duplicate detection', () async {
      final Directory dir = _tempDir();
      final File source = _writeSource(dir, 'one.png', _pngWith(1));
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      await storage.ensureDirectories();
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder other = await repo.createFolder(name: 'Other');
      final _QueuedPicker picker = _QueuedPicker(<List<PickedImage>>[
        <PickedImage>[PickedImage(sourcePath: source.path, name: 'one.png')],
        <PickedImage>[PickedImage(sourcePath: source.path, name: 'one.png')],
        <PickedImage>[
          PickedImage(
            sourcePath: _writeSource(dir, 'two.png', _pngWith(2)).path,
            name: 'two.png',
          ),
        ],
      ]);
      final ImportService service = ImportService(
        repository: repo,
        storage: storage,
        picker: picker,
        validator: const _SkipDecodeValidator(),
      );

      // Import directly into the open folder.
      final ImportSummary? first = await service.pickAndImport(
        folderId: work.id,
      );
      expect(first!.saved, 1);
      expect(repo.rows.single.folderId, work.id);
      expect(repo.rows.single.lifecycleStatus, LifecycleStatus.ready);
      expect(repo.rows.single.contentSha256, isNotNull);

      // Same bytes are still skipped as a duplicate, even for another folder.
      final ImportSummary? duplicate = await service.pickAndImport(
        folderId: other.id,
      );
      expect(duplicate!.saved, 0);
      expect(duplicate.duplicates, 1);
      expect(repo.rows.length, 1);
      expect(repo.rows.single.folderId, work.id);

      // Global import (no folder) leaves the screenshot Unfiled.
      final ImportSummary? global = await service.pickAndImport();
      expect(global!.saved, 1);
      final Screenshot unfiled = repo.rows.firstWhere(
        (Screenshot s) => s.id != 1,
      );
      expect(unfiled.folderId, isNull);
      expect(unfiled.originalFilename, 'two.png');
    });

    test('creating an importing row for an unknown folder fails safely', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      await expectLater(
        repo.createImporting(
          imagePath: 'images/x.png',
          originalFilename: 'x.png',
          importedAt: DateTime.utc(2026),
          folderId: 999,
        ),
        throwsStateError,
      );
      expect(repo.rows, isEmpty);
    });

    testWidgets(
      'Library import uses the open folder and global import stays Unfiled',
      (tester) async {
        final Directory dir = _tempDir();
        final File sourceA = _writeSource(dir, 'global.png', _pngWith(3));
        final File sourceB = _writeSource(dir, 'infolder.png', _pngWith(4));
        final ArchiveStorageService storage = ArchiveStorageService(
          rootPath: '${dir.path}/archive',
        );
        final FakeScreenshotRepository repo = FakeScreenshotRepository();
        final Folder work = await repo.createFolder(name: 'Work');
        final _QueuedPicker picker = _QueuedPicker(<List<PickedImage>>[
          <PickedImage>[
            PickedImage(sourcePath: sourceA.path, name: 'global.png'),
          ],
          <PickedImage>[
            PickedImage(sourcePath: sourceB.path, name: 'infolder.png'),
          ],
        ]);
        final ImportController controller = ImportController(
          service: ImportService(
            repository: repo,
            storage: storage,
            picker: picker,
            validator: const _SkipDecodeValidator(),
          ),
        );
        final deps = await buildTestDependencies(
          screenshots: repo,
          storage: storage,
          picker: picker,
          importController: controller,
        );
        await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Library'));
        await tester.pumpAndSettle();

        // Global Library import (All screenshots view) defaults to Unfiled.
        await tester.tap(find.byTooltip(AppStrings.importScreenshots));
        await tester.pump();
        await _pumpUntilFound(tester, find.text(AppStrings.importSuccess));
        expect(repo.rows.single.folderId, isNull);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        // Import from inside an open folder defaults to that folder.
        await tester.tap(
          find.byKey(const ValueKey<String>('library-view-folders')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Work'));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.folderEmpty), findsOneWidget);
        await tester.tap(find.byTooltip(AppStrings.importScreenshots));
        await tester.pump();
        await _pumpUntilFound(tester, find.text(AppStrings.importSuccess));
        final Screenshot imported = repo.rows.firstWhere(
          (Screenshot s) => s.id != 1,
        );
        expect(imported.folderId, work.id);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(find.text('infolder.png'), findsOneWidget);
      },
    );
  });

  group('M21-D batch move to folder', () {
    test('moves ready items, reports failures accurately and enforces the 50 limit',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      await repo.createFolder(name: 'Other');
      for (int id = 1; id <= 3; id++) {
        repo.addForTest(_shot(id));
      }
      final Folder other = (await repo.childFolders(null)).firstWhere(
        (Folder f) => f.name == 'Other',
      );
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: _tempDir().path,
      );
      final BatchActionsService service = BatchActionsService(
        repository: repo,
        storage: storage,
        deletionService: ScreenshotDeletionService(
          repository: repo,
          storage: storage,
        ),
      );

      final BatchActionResult moved = await service.moveToFolder(
        <int>[1, 2, 2, 3, 404],
        work.id,
      );
      expect(moved.succeeded, 3);
      expect(moved.failedIds, <int>[404]);
      expect((await repo.getById(1))!.folderId, work.id);
      expect((await repo.getById(3))!.folderId, work.id);

      // Move back to Unfiled.
      final BatchActionResult unfiled = await service.moveToFolder(
        <int>[1, 2],
        null,
      );
      expect(unfiled.succeeded, 2);
      expect(unfiled.allSucceeded, isTrue);
      expect((await repo.getById(1))!.folderId, isNull);
      expect((await repo.getById(2))!.folderId, isNull);

      // Unknown destination: transaction fails, nothing changes.
      final BatchActionResult bad = await service.moveToFolder(
        <int>[3],
        999,
      );
      expect(other.id, isNot(999));
      expect(bad.succeeded, 0);
      expect(bad.failedIds, <int>[3]);
      expect((await repo.getById(3))!.folderId, work.id);

      // The 50-item limit is enforced before any change.
      final BatchActionResult tooMany = await service.moveToFolder(
        List<int>.generate(51, (int i) => i + 1),
        work.id,
      );
      expect(tooMany.succeeded, 0);
      expect(tooMany.failedIds.length, 51);
      expect((await repo.getById(1))!.folderId, isNull);
    });

    testWidgets('selection bar moves screenshots to a folder and to Unfiled',
        (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      repo.addForTest(_shot(1, filename: 'first.png'));
      repo.addForTest(_shot(2, filename: 'second.png'));
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      Finder inPicker(String text) => find.descendant(
        of: find.byType(FolderPickerSheet),
        matching: find.text(text),
      );

      // Select two screenshots and move them into Work.
      await tester.longPress(find.byKey(const ValueKey<int>(1)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<int>(2)));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.byTooltip(AppStrings.batchMoveToFolder));
      await tester.pumpAndSettle();
      await tester.tap(inPicker('Work'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, AppStrings.moveHere),
      );
      await tester.pumpAndSettle();
      expect(repo.rows.map((Screenshot s) => s.folderId).toSet(), <int?>{work.id});
      expect(find.text(AppStrings.batchMovedToFolder(2)), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Select one and move it to Unfiled.
      await tester.longPress(find.byKey(const ValueKey<int>(1)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.batchMoveToFolder));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('folder_picker_destination')),
            )
            .data,
        AppStrings.unfiled,
      );
      await tester.tap(
        find.widgetWithText(FilledButton, AppStrings.moveHere),
      );
      await tester.pumpAndSettle();
      expect((await repo.getById(1))!.folderId, isNull);
      expect((await repo.getById(2))!.folderId, work.id);
      expect(find.text(AppStrings.batchMovedToUnfiled(1)), findsOneWidget);
    });
  });

  group('M21-D folder-scoped search', () {
    test('global by default, direct vs descendants, combined filters and paths',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder receipts = await repo.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      final Folder archive = await repo.createFolder(name: 'Archive');
      repo.addForTest(_shot(1, folderId: work.id, text: 'receipt alpha'));
      repo.addForTest(
        _shot(
          2,
          folderId: receipts.id,
          categoryId: 2,
          favorite: true,
          text: 'receipt beta',
        ),
      );
      repo.addForTest(_shot(3, folderId: archive.id, text: 'receipt gamma'));
      repo.addForTest(_shot(4, text: 'receipt delta'));

      final SettingsController settings = SettingsController(
        FakeSettingsRepository(),
      );
      await settings.load();
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      await _wait();
      expect(vm.folderFilterId, isNull);
      expect(vm.folderPathFor(receipts.id), 'Work > Receipts');
      expect(vm.folderPathFor(null), isNull);

      vm.setQuery('receipt');
      await _wait();
      // Global search spans every folder by default.
      expect(vm.total, 4);

      await vm.selectFolder(work.id);
      await _wait();
      expect(vm.total, 1);
      expect(vm.results.single.id, 1);
      expect(vm.selectedFolderPath, 'Work');
      expect(vm.includeDescendantFolders, isFalse);

      await vm.setIncludeDescendants(true);
      await _wait();
      expect(vm.total, 2);
      expect(vm.results.map((Screenshot s) => s.id).toSet(), <int>{1, 2});

      // Combine folder scope with category and favorites filters.
      await vm.selectCategory(2);
      await vm.selectFavoritesOnly(true);
      await _wait();
      expect(vm.results.map((Screenshot s) => s.id), <int>[2]);
      expect(vm.total, 1);

      // Clear all filters resets folder scope and include-subfolders.
      await vm.clearAllFilters();
      await _wait();
      expect(vm.folderFilterId, isNull);
      expect(vm.includeDescendantFolders, isFalse);
      expect(vm.selectedFolderPath, isNull);
      expect(vm.total, 4);
      expect(vm.normalizedQuery, 'receipt');

      // Unfiled-only filter does not exist here; Unfiled is found globally.
      await vm.selectFolder(work.id);
      await _wait();
      expect(vm.results.any((Screenshot s) => s.id == 4), isFalse);

      // A deleted folder scope resets safely to all folders.
      await vm.selectFolder(archive.id);
      await _wait();
      expect(vm.results.map((Screenshot s) => s.id), <int>[3]);
      await repo.deleteFolder(archive.id);
      await _wait();
      expect(vm.folderFilterId, isNull);
      expect(vm.total, 4);
      vm.dispose();
    });

    test('folder-scoped search keeps 30-record pagination accurate', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder child = await repo.createFolder(
        name: 'Child',
        parentId: work.id,
      );
      for (int id = 1; id <= 35; id++) {
        repo.addForTest(_shot(id, folderId: work.id, text: 'receipt $id'));
      }
      for (int id = 36; id <= 37; id++) {
        repo.addForTest(_shot(id, folderId: child.id, text: 'receipt $id'));
      }
      repo.addForTest(_shot(38, folderId: null, text: 'receipt other'));
      final SettingsController settings = SettingsController(
        FakeSettingsRepository(),
      );
      await settings.load();
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      await _wait();
      vm.setQuery('receipt');
      await _wait();
      await vm.selectFolder(work.id);
      await vm.setIncludeDescendants(true);
      await _wait();
      expect(vm.total, 37);
      expect(vm.results.length, 30);
      expect(vm.hasMore, isTrue);
      await vm.loadMore();
      await _wait();
      expect(vm.results.length, 37);
      expect(vm.hasMore, isFalse);
      expect(vm.results.map((Screenshot s) => s.id).toSet().length, 37);
      vm.dispose();
    });

    testWidgets('Search screen folder chip, include subfolders and path label',
        (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder receipts = await repo.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      await repo.createFolder(name: 'Archive');
      repo.addForTest(
        _shot(1, folderId: work.id, text: 'receipt alpha', filename: 'work_alpha.png'),
      );
      repo.addForTest(
        _shot(
          2,
          folderId: receipts.id,
          text: 'receipt beta',
          filename: 'nested_beta.png',
        ),
      );
      repo.addForTest(
        _shot(3, text: 'receipt gamma', filename: 'archive_gamma.png'),
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'receipt');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchResultCount(3)), findsOneWidget);

      // Shared filter sheet lists folder paths and filters to a folder.
      await tester.tap(find.byKey(const ValueKey<String>('search-filter-button')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.filterTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('filter-folder-row')));
      await tester.pumpAndSettle();
      expect(find.text('Work > Receipts'), findsWidgets);
      await tester.tap(
        find.byKey(ValueKey<String>('filter-folder-${work.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchResultCount(1)), findsOneWidget);
      expect(find.text('work_alpha.png'), findsOneWidget);
      expect(find.text('nested_beta.png'), findsNothing);
      expect(find.text('archive_gamma.png'), findsNothing);

      // Include subfolders widens the same folder scope.
      await tester.tap(find.byKey(const ValueKey<String>('search-filter-button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-include-subfolders')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchResultCount(2)), findsOneWidget);
      expect(find.text('nested_beta.png'), findsOneWidget);
      expect(find.text('Work > Receipts'), findsWidgets);
      expect(find.text('archive_gamma.png'), findsNothing);
    });
  });
}
