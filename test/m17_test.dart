import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/library_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/batch_actions_service.dart';
import 'package:resibobai/data/services/deletion_service.dart';
import 'package:resibobai/data/services/share_port.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, {int categoryId = Category.othersId}) => Screenshot(
  id: id,
  imagePath: 'images/shot_$id.png',
  originalFilename: 'shot_$id.png',
  categoryId: categoryId,
  categorySource: CategorySource.automatic,
  ocrText: '',
  searchText: '',
  ocrStatus: OcrStatus.noText,
  ocrErrorCode: null,
  ocrAttempts: 1,
  importedAt: DateTime.utc(2026, 2, 1, 8, id),
  updatedAt: DateTime.utc(2026, 2, 1, 8, id),
  fileSizeBytes: 10,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename('shot_$id.png'),
);

class _FakeSharePort implements SharePort {
  final List<List<String>> batches = <List<String>>[];
  bool fail = false;

  @override
  Future<void> shareFile({required String absolutePath}) async {
    batches.add(<String>[absolutePath]);
  }

  @override
  Future<void> shareFiles({required List<String> absolutePaths}) async {
    if (fail) throw Exception('share failed');
    batches.add(List<String>.of(absolutePaths));
  }
}

class _InstantDeletionService extends ScreenshotDeletionService {
  _InstantDeletionService({required super.repository, required super.storage});

  @override
  Future<DeleteResult> deleteById(int id) async {
    await repository.removeRecord(id);
    return DeleteResult.deleted;
  }
}

class _PartialDeletionService extends ScreenshotDeletionService {
  _PartialDeletionService({
    required super.repository,
    required super.storage,
    required this.failIds,
  });

  final Set<int> failIds;

  @override
  Future<DeleteResult> deleteById(int id) async {
    if (failIds.contains(id)) return DeleteResult.failed;
    return super.deleteById(id);
  }
}

void main() {
  group('Selection state', () {
    test('limit, select all loaded, clear, exit and filter reset', () async {
      final SettingsController settings = SettingsController(
        FakeSettingsRepository(),
      );
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: List<Screenshot>.generate(55, (i) => _shot(i + 1)),
      );
      final LibraryViewModel vm = LibraryViewModel(
        repository: repo,
        settings: settings,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.items.length, 30);
      expect(vm.enterSelection(1), isTrue);
      expect(vm.selectionMode, isTrue);
      expect(vm.selectedCount, 1);
      expect(vm.toggleSelection(2), isTrue);
      expect(vm.selectedCount, 2);
      expect(vm.toggleSelection(2), isTrue);
      expect(vm.selectedCount, 1);
      for (int i = 3; i <= 50; i++) {
        expect(vm.toggleSelection(i), isTrue);
      }
      expect(vm.selectedCount, 49);
      expect(vm.toggleSelection(51), isTrue);
      expect(vm.selectedCount, 50);
      expect(vm.toggleSelection(52), isFalse);
      expect(vm.selectedCount, 50);
      vm.clearSelection();
      expect(vm.selectedCount, 0);
      expect(vm.selectionMode, isTrue);
      vm.exitSelection();
      expect(vm.selectionMode, isFalse);

      vm.enterSelection(vm.items.first.id);
      expect(vm.selectAllLoaded(), 29);
      expect(vm.selectedCount, 30);
      expect(vm.consumeSelectionClearedNotice(), isFalse);
      await vm.selectCategory(Category.chatsId);
      expect(vm.selectionMode, isFalse);
      expect(vm.selectedCount, 0);
      expect(vm.consumeSelectionClearedNotice(), isTrue);
      expect(vm.consumeSelectionClearedNotice(), isFalse);
      vm.dispose();
    });
  });

  group('Batch actions service', () {
    test('category and favorite update only ready rows', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(1),
          _shot(2),
          _shot(3).copyWith(lifecycleStatus: LifecycleStatus.importing),
        ],
      );
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: Directory.systemTemp.createTempSync('resibobai_m17_').path,
      );
      final BatchActionsService service = BatchActionsService(
        repository: repo,
        storage: storage,
        deletionService: ScreenshotDeletionService(
          repository: repo,
          storage: storage,
        ),
        sharePort: _FakeSharePort(),
      );
      final BatchActionResult fav = await service.setFavorite(
        <int>[1, 2, 3],
        true,
      );
      expect(fav.succeeded, 2);
      expect(fav.failed, 1);
      expect((await repo.getById(1))!.isFavorite, isTrue);
      expect((await repo.getById(3))!.isFavorite, isFalse);

      final BatchActionResult cat = await service.setCategory(
        <int>[1, 2],
        Category.chatsId,
      );
      expect(cat.succeeded, 2);
      expect(cat.allSucceeded, isTrue);
      final Screenshot one = (await repo.getById(1))!;
      expect(one.categoryId, Category.chatsId);
      expect(one.categorySource, CategorySource.manual);
      expect(one.isFavorite, isTrue);
    });

    test('share preflights files and enforces the 10-image cap', () async {
      final Directory temp = Directory.systemTemp.createTempSync(
        'resibobai_m17_share_',
      );
      addTearDown(() {
        try {
          temp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${temp.path}${Platform.pathSeparator}archive',
      );
      storage.ensureDirectoriesSyncForTest();
      final _FakeSharePort sharePort = _FakeSharePort();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: List<Screenshot>.generate(12, (i) => _shot(i + 1)),
      );
      final BatchActionsService service = BatchActionsService(
        repository: repo,
        storage: storage,
        deletionService: ScreenshotDeletionService(
          repository: repo,
          storage: storage,
        ),
        sharePort: sharePort,
      );

      // More than 10 selections are refused without partial sharing.
      final BatchShareResult tooMany = await service.share(
        List<int>.generate(11, (i) => i + 1),
      );
      expect(tooMany.shared, isFalse);
      expect(sharePort.batches, isEmpty);

      // Missing archive file blocks the whole share.
      final BatchShareResult missing = await service.share(<int>[1, 2]);
      expect(missing.shared, isFalse);
      expect(missing.missingIds, <int>[1, 2]);
      expect(sharePort.batches, isEmpty);

      // Existing files share in one explicit call.
      for (final int id in <int>[1, 2]) {
        final File file = File(storage.absolutePathFor('images/shot_$id.png'));
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync(<int>[1, 2, 3]);
      }
      final BatchShareResult ok = await service.share(<int>[1, 2]);
      expect(ok.shared, isTrue);
      expect(sharePort.batches.single.length, 2);
    });

    test('delete reports partial failure counts accurately', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1), _shot(2), _shot(3)],
      );
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: Directory.systemTemp.createTempSync('resibobai_m17_del_').path,
      );
      final BatchActionsService service = BatchActionsService(
        repository: repo,
        storage: storage,
        deletionService: _PartialDeletionService(
          repository: repo,
          storage: storage,
          failIds: <int>{2},
        ),
        sharePort: _FakeSharePort(),
      );
      final BatchActionResult result = await service.delete(<int>[1, 2, 3]);
      expect(result.succeeded, 2);
      expect(result.failedIds, <int>[2]);
      expect(await repo.getById(1), isNull);
      expect(await repo.getById(2), isNotNull);
      expect(await repo.getById(3), isNull);
      expect(repo.rows.length, 1);
    });
  });

  group('Batch selection UI', () {
    testWidgets('long press selects, select all, batch favorite and category',
        (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1), _shot(2), _shot(3)],
      );
      final _FakeSharePort sharePort = _FakeSharePort();
      final deps = await buildTestDependencies(
        screenshots: repo,
        sharePort: sharePort,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('shot_1.png'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);

      await tester.tap(find.text('shot_2.png'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);

      // Deselect all: actions are disabled with zero selected.
      await tester.tap(find.text(AppStrings.clearSelection));
      await tester.pumpAndSettle();
      expect(find.text('0 selected'), findsOneWidget);
      final IconButton shareButton = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.share_outlined),
      );
      expect(shareButton.onPressed, isNull);

      await tester.tap(find.text(AppStrings.selectAllLoaded));
      await tester.pumpAndSettle();
      expect(find.text('3 selected'), findsOneWidget);

      await tester.tap(find.byTooltip(AppStrings.addToFavorites));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.batchFavoriteUpdated), findsOneWidget);
      expect(find.text('3 selected'), findsNothing);
      for (int i = 1; i <= 3; i++) {
        expect((await repo.getById(i))!.isFavorite, isTrue);
      }
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Batch category change.
      await tester.longPress(find.text('shot_1.png'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.changeCategory));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chats').last);
      await tester.pumpAndSettle();
      final Screenshot row = (await repo.getById(1))!;
      expect(row.categoryId, Category.chatsId);
      expect(row.categorySource, CategorySource.manual);
    });

    testWidgets('back exits selection; delete confirms exact count', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[_shot(1), _shot(2)],
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        deletionService: _InstantDeletionService(
          repository: repo,
          storage: ArchiveStorageService(
            rootPath: Directory.systemTemp.createTempSync('resibobai_m17_').path,
          ),
        ),
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('shot_1.png'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsNothing);
      expect(find.text(AppStrings.libraryTitle), findsWidgets);

      await tester.longPress(find.text('shot_1.png'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('shot_2.png'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      final Finder deleteAction = find.byTooltip(AppStrings.delete);
      expect(deleteAction, findsOneWidget);
      await tester.ensureVisible(deleteAction);
      await tester.pumpAndSettle();
      await tester.tap(deleteAction);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.deleteSelectedTitle), findsOneWidget);
      expect(
        find.textContaining('for 2 screenshots'),
        findsOneWidget,
      );
      expect(
        find.textContaining('original images in your gallery are not changed'),
        findsOneWidget,
      );
      await tester.tap(find.text(AppStrings.cancel));
      await tester.pumpAndSettle();
      expect(repo.rows.length, 2);

      await tester.ensureVisible(deleteAction);
      await tester.pumpAndSettle();
      await tester.tap(deleteAction);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.delete));
      await tester.pumpAndSettle();
      expect(repo.rows, isEmpty);
      expect(find.text('2 screenshots deleted.'), findsOneWidget);
      expect(find.text('2 selected'), findsNothing);
      expect(find.text(AppStrings.emptyLibrary), findsOneWidget);
    });
  });
}

extension on ArchiveStorageService {
  void ensureDirectoriesSyncForTest() {
    Directory(imagesDirectory).createSync(recursive: true);
  }
}
