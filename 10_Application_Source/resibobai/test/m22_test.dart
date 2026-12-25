import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/folder_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/models/tag.dart';
import 'package:resibobai/data/services/resibo_database.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(
  int id, {
  int? folderId,
  int categoryId = Category.othersId,
  bool favorite = false,
  String note = '',
  String ocrText = 'synthetic',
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
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    isFavorite: favorite,
    personalNote: note,
    searchNote: normalizeText(note),
    importedAt: DateTime.utc(2026, 5, 1, 8, id),
    updatedAt: DateTime.utc(2026, 5, 1, 8, id),
    fileSizeBytes: 128,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
  );
}

void main() {
  group('Real SQLite (host FFI) — fresh schema, migrations and integrity', () {
    late Directory tempDir;

    setUpAll(() {
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
    });

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('resibobai_m22_');
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('sequential v1 → v11 upgrade preserves data and runs category migration',
        () async {
      final String path = '${tempDir.path}/v1_to_v10.db';
      await _createV1Database(path);
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);

      // v9: only the eight built-in categories plus the untouched custom one.
      final List<Category> categories = await db.categories();
      final Set<int> ids = categories.map((Category c) => c.id).toSet();
      expect(ids, <int>{1, 2, 3, 4, 6, 8, 9, 11});
      expect(ids.intersection(Category.removedBuiltInIds.toSet()), isEmpty);
      expect(categories.firstWhere((Category c) => c.id == 6).name, 'Others');
      expect(categories.last.id, Category.othersId);

      // Retired-category screenshots move to Others with a manual source.
      for (final int id in <int>[2, 3, 4, 5]) {
        final Screenshot row = (await db.getById(id))!;
        expect(row.categoryId, Category.othersId, reason: 'row $id');
        expect(row.categorySource, CategorySource.manual, reason: 'row $id');
        expect(row.ocrText, 'ocr text $id');
        expect(row.originalFilename, 'legacy_$id.png');
        expect(row.imagePath, 'images/legacy_$id.png');
        expect(row.lifecycleStatus, LifecycleStatus.ready);
        expect(row.fileSizeBytes, 100 + id);
        expect(row.importedAt, DateTime.utc(2026, 1, 1, 8, id));
      }
      // Retained category and custom category rows keep their classification.
      final Screenshot receipts = (await db.getById(1))!;
      expect(receipts.categoryId, Category.receiptsId);
      expect(receipts.categorySource, CategorySource.manual);
      expect(receipts.ocrText, 'receipt text');
      expect(receipts.searchText, 'receipt text');
      expect(receipts.updatedAt, DateTime.utc(2026, 1, 1, 8, 1));
      // v11: the retired custom category moves to Others with manual source,
      // keeps its name as searchable legacy metadata and gets a migrated folder.
      final Screenshot custom = (await db.getById(6))!;
      expect(custom.categoryId, Category.othersId);
      expect(custom.categorySource, CategorySource.manual);
      expect(custom.legacyCategory, 'Bills');
      expect(custom.searchLegacyCategory, 'bills');
      final List<Folder> customPath = await db.folderPath(custom.folderId!);
      expect(customPath.map((Folder f) => f.name).toList(), <String>[
        'Migrated categories',
        'Bills',
      ]);
      expect(await db.countSearchReady(normalizedQuery: 'bills'), 1);

      // Settings from v1 survive and the v8 setting default exists.
      expect(await db.getValue('theme_mode'), 'dark');
      expect(await db.getValue('onboarding_completed'), 'true');
      expect(await db.getValue('search_history_enabled'), 'false');

      // New v4–v10 features work on upgraded records.
      final Folder folder = await db.createFolder(name: 'Upgraded');
      await db.moveScreenshotToFolder(1, folder.id);
      await db.setFavorite(1, true, updatedAt: DateTime.utc(2026, 6, 1));
      await db.updatePersonalNote(
        1,
        'kept note',
        updatedAt: DateTime.utc(2026, 6, 1),
      );
      final Tag tag = await db.createTag('tax');
      await db.attachTag(1, tag.id);
      final Screenshot updated = (await db.getById(1))!;
      expect(updated.folderId, folder.id);
      expect(updated.isFavorite, isTrue);
      expect(updated.personalNote, 'kept note');
      expect((await db.tagsForScreenshot(1)).single.name, 'tax');
      expect(updated.categoryId, Category.receiptsId);

      // Reopen keeps everything at v10.
      await db.close();
      final ResiboDatabase reopened = ResiboDatabase(databasePathOverride: path);
      await reopened.open();
      addTearDown(reopened.close);
      final Screenshot persisted = (await reopened.getById(1))!;
      expect(persisted.folderId, folder.id);
      expect(persisted.personalNote, 'kept note');
      expect(persisted.isFavorite, isTrue);
      expect(
        (await reopened.childFolders(null)).any(
          (Folder f) => f.name == 'Upgraded',
        ),
        isTrue,
      );
      await reopened.close();

      final Database raw = await databaseFactoryFfi.openDatabase(path);
      expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(
        (await raw.rawQuery('PRAGMA user_version')).single.values.first,
        ResiboDatabase.schemaVersion,
      );
      await raw.close();
    });

    test('fresh v11: categories, folders, combined scoped search and integrity',
        () async {
      final String path = '${tempDir.path}/fresh_v10.db';
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);

      expect(ResiboDatabase.schemaVersion, 11);
      final List<Category> categories = await db.categories();
      expect(categories.map((Category c) => c.id).toList(), <int>[
        1, 2, 3, 4, 8, 9, 11, 6,
      ]);
      expect(categories.last.id, Category.othersId);

      // Nested folders: five levels allowed, sixth rejected.
      final Folder work = await db.createFolder(name: 'Work');
      final Folder receipts = await db.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      final Folder archive = await db.createFolder(name: 'Archive');
      expect(
        () => db.createFolder(name: 'work'),
        throwsA(isA<StateError>()),
      );
      Folder deep = work;
      for (int level = 2; level <= maxFolderDepth; level++) {
        deep = await db.createFolder(name: 'L$level', parentId: deep.id);
      }
      expect(
        () => db.createFolder(name: 'L6', parentId: deep.id),
        throwsA(isA<StateError>()),
      );
      // Cycle and move-conflict checks leave data unchanged.
      expect(() => db.moveFolder(work.id, deep.id), throwsA(isA<StateError>()));
      final Folder container = await db.createFolder(name: 'Container');
      await db.createFolder(name: 'Receipts', parentId: container.id);
      expect(
        () => db.moveFolder(receipts.id, container.id),
        throwsA(isA<FolderConflictException>()),
      );
      expect((await db.folderPath(receipts.id)).last.parentId, work.id);

      // Import into folders and Unfiled, run OCR and metadata actions.
      Future<int> import(
        String name, {
        int? folderId,
        String text = '',
        int categoryId = Category.othersId,
        bool favorite = false,
        String note = '',
      }) async {
        final int id = await db.createImporting(
          imagePath: 'images/$name',
          originalFilename: name,
          importedAt: DateTime.utc(2026, 5, 1, 8, 0),
          folderId: folderId,
        );
        await db.markReady(id, 64, DateTime.utc(2026, 5, 1, 8, 0));
        if (text.isNotEmpty) {
          await db.claimForOcr(id, DateTime.utc(2026, 5, 1, 8, 1));
          await db.completeOcr(
            id: id,
            rawText: text,
            normalizedText: normalizeText(text),
            categoryId: categoryId,
            updatedAt: DateTime.utc(2026, 5, 1, 8, 1),
          );
        }
        if (favorite) {
          await db.setFavorite(id, true, updatedAt: DateTime.utc(2026, 5, 1));
        }
        if (note.isNotEmpty) {
          await db.updatePersonalNote(
            id,
            note,
            updatedAt: DateTime.utc(2026, 5, 1),
          );
        }
        return id;
      }

      final int direct = await import(
        'direct.png',
        folderId: work.id,
        text: 'Payment receipt alpha',
        categoryId: Category.receiptsId,
        favorite: true,
        note: 'keep this',
      );
      final int nested = await import(
        'nested.png',
        folderId: receipts.id,
        text: 'Payment receipt beta',
      );
      final int unfiled = await import(
        'unfiled.png',
        text: 'Payment receipt gamma',
        categoryId: Category.receiptsId,
      );
      final int archived = await import(
        'archived.png',
        folderId: archive.id,
        text: 'Payment receipt delta',
        favorite: true,
      );
      expect((await db.getById(nested))!.categoryId, Category.othersId);
      await db.updateCategory(
        nested,
        Category.receiptsId,
        manual: true,
        updatedAt: DateTime.utc(2026, 5, 1),
      );
      final Tag tag = await db.createTag('tax');
      await db.attachTag(nested, tag.id);

      // Direct vs include descendants.
      expect(await db.countReady(folderId: work.id), 1);
      expect(
        await db.countReady(folderId: work.id, includeDescendantFolders: true),
        2,
      );
      expect(await db.unfiledCount(), 1);
      expect(
        await db.countReady(unfiledOnly: true),
        1,
      );
      expect((await db.getById(unfiled))!.folderId, isNull);

      // Folder scope combines with query, category, favorite, tag and dates.
      final List<Screenshot> scoped = await db.searchReady(
        normalizedQuery: 'payment',
        folderId: work.id,
        includeDescendantFolders: true,
        categoryId: Category.receiptsId,
        favoritesOnly: true,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(scoped.map((Screenshot s) => s.id), <int>[direct]);
      final List<Screenshot> tagged = await db.searchReady(
        normalizedQuery: 'payment',
        folderId: work.id,
        includeDescendantFolders: true,
        tagId: tag.id,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(tagged.map((Screenshot s) => s.id), <int>[nested]);
      expect(
        await db.countSearchReady(
          normalizedQuery: 'payment',
          folderId: work.id,
          includeDescendantFolders: true,
          importedFromMs: DateTime.utc(2026, 5, 1).millisecondsSinceEpoch,
          importedToMs: DateTime.utc(2026, 5, 2).millisecondsSinceEpoch,
        ),
        2,
      );
      expect(
        await db.countSearchReady(
          normalizedQuery: 'payment',
          folderId: work.id,
          includeDescendantFolders: true,
          importedFromMs: DateTime.utc(2026, 5, 2).millisecondsSinceEpoch,
        ),
        0,
      );
      // Global search spans every folder and Unfiled.
      expect(await db.countSearchReady(normalizedQuery: 'payment'), 4);
      expect(
        await db.searchReady(
          normalizedQuery: 'keep',
          folderId: work.id,
          includeDescendantFolders: true,
          sort: LibrarySortOrder.newestFirst,
          limit: 30,
          offset: 0,
        ),
        hasLength(1),
      );

      // Folder-scoped pagination.
      for (int i = 0; i < 32; i++) {
        final int bulkId = await db.createImporting(
          imagePath: 'images/bulk_$i.png',
          originalFilename: 'bulk_$i.png',
          importedAt: DateTime.utc(2026, 5, 1, 9, i),
          folderId: work.id,
        );
        await db.markReady(bulkId, 10, DateTime.utc(2026, 5, 1, 9, i));
      }
      expect(await db.countReady(folderId: work.id), 33);
      final List<Screenshot> page1 = await db.readyScreenshots(
        folderId: work.id,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      final List<Screenshot> page2 = await db.readyScreenshots(
        folderId: work.id,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 30,
      );
      expect(page1, hasLength(30));
      expect(page2, hasLength(3));
      expect(
        <int>{...page1.map((Screenshot s) => s.id), ...page2.map((Screenshot s) => s.id)}
            .length,
        33,
      );

      // Folder deletion moves direct content up and preserves metadata/files.
      final FolderDeleteResult removed = await db.deleteFolder(receipts.id);
      expect(removed.movedScreenshots, 1);
      expect(removed.movedSubfolders, 0);
      final Screenshot movedNested = (await db.getById(nested))!;
      expect(movedNested.folderId, work.id);
      expect(movedNested.categoryId, Category.receiptsId);
      expect(movedNested.categorySource, CategorySource.manual);
      expect((await db.tagsForScreenshot(nested)).single.id, tag.id);
      expect(movedNested.ocrText, 'Payment receipt beta');
      final FolderDeleteResult removedWork = await db.deleteFolder(work.id);
      expect(removedWork.movedScreenshots, 34);
      expect((await db.getById(direct))!.folderId, isNull);
      expect((await db.getById(direct))!.isFavorite, isTrue);
      expect((await db.getById(direct))!.personalNote, 'keep this');
      expect((await db.getById(nested))!.folderId, isNull);
      expect((await db.getById(archived))!.folderId, archive.id);
      expect(await db.countReady(), 36);

      // Direct foreign-key violations are rejected by SQLite itself.
      await db.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      addTearDown(raw.close);
      await raw.execute('PRAGMA foreign_keys = ON');
      expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await expectLater(
        () => raw.update(
          'screenshots',
          <String, Object?>{'folder_id': 9999},
          where: 'id = ?',
          whereArgs: <Object?>[direct],
        ),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        () => raw.insert('folders', <String, Object?>{
          'parent_id': 9999,
          'name': 'Bad',
          'name_key': 'bad',
          'created_at': 1,
          'updated_at': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        () => raw.insert('folders', <String, Object?>{
          'parent_id': work.id,
          'name': 'archive',
          'name_key': 'archive',
          'created_at': 1,
          'updated_at': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
      expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    });
  });

  testWidgets(
    'organization workflow: nested folder delete keeps metadata and search path',
    (tester) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      final Folder receipts = await repo.createFolder(
        name: 'Receipts',
        parentId: work.id,
      );
      await repo.createFolder(name: 'Archive');
      repo.addForTest(
        _shot(
          1,
          folderId: receipts.id,
          categoryId: Category.receiptsId,
          favorite: true,
          note: 'keep this',
          ocrText: 'payment 85',
          filename: 'receipt_one.png',
        ),
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      // Navigate to the nested folder through the folder UI.
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(ChoiceChip, AppStrings.libraryViewFolders),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Receipts'));
      await tester.pumpAndSettle();
      expect(find.text('receipt_one.png'), findsOneWidget);

      // Delete the nested folder: screenshot moves to Work and keeps metadata.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(
        find.byTooltip(AppStrings.folderActionsFor('Receipts')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.deleteFolder));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, AppStrings.delete));
      await tester.pumpAndSettle();
      expect(await repo.folderPath(receipts.id), isEmpty);
      final Screenshot row = (await repo.getById(1))!;
      expect(row.folderId, work.id);
      expect(row.isFavorite, isTrue);
      expect(row.personalNote, 'keep this');
      expect(row.categoryId, Category.receiptsId);
      expect(row.ocrText, 'payment 85');
      expect(find.text('receipt_one.png'), findsOneWidget);

      // Search in the parent folder finds the moved screenshot with its path.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'keep this');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilterChip, AppStrings.allFolders),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Work'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.searchResultCount(1)), findsOneWidget);
      expect(find.text('receipt_one.png'), findsOneWidget);
      expect(find.text('Work'), findsWidgets);
    },
  );
}

Future<void> _createV1Database(String path) async {
  final Database old = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL UNIQUE,
            sort_order INTEGER NOT NULL
          )
        ''');
        // v1 already carried search_filename (no later migration adds it).
        await db.execute('''
          CREATE TABLE screenshots (
            id INTEGER PRIMARY KEY,
            image_path TEXT NOT NULL UNIQUE,
            original_filename TEXT NOT NULL,
            category_id INTEGER NOT NULL DEFAULT 6 REFERENCES categories(id),
            category_source TEXT NOT NULL DEFAULT 'automatic'
              CHECK (category_source IN ('automatic', 'manual')),
            ocr_text TEXT NOT NULL DEFAULT '',
            search_text TEXT NOT NULL DEFAULT '',
            search_filename TEXT NOT NULL DEFAULT '',
            ocr_status TEXT NOT NULL DEFAULT 'pending'
              CHECK (ocr_status IN ('pending', 'processing', 'recognized', 'no_text', 'failed')),
            ocr_error_code TEXT,
            ocr_attempts INTEGER NOT NULL DEFAULT 0 CHECK (ocr_attempts >= 0),
            imported_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            file_size_bytes INTEGER NOT NULL DEFAULT 0 CHECK (file_size_bytes >= 0),
            lifecycle_status TEXT NOT NULL
              CHECK (lifecycle_status IN ('importing', 'ready', 'deleting'))
          )
        ''');
        await db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_screenshots_category_id ON screenshots(category_id)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_imported_at ON screenshots(imported_at)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_ocr_status ON screenshots(ocr_status)',
        );
        final Map<int, String> legacyCategories = <int, String>{
          1: 'Chats',
          2: 'Receipts',
          3: 'Work & Study',
          4: 'Notes',
          5: 'Memes',
          6: 'Others',
          7: 'Places & Travel',
          10: 'Food & Drinks',
          12: 'Inspiration',
          100: 'Bills',
        };
        int order = 1;
        for (final MapEntry<int, String> entry in legacyCategories.entries) {
          await db.insert('categories', <String, Object?>{
            'id': entry.key,
            'name': entry.value,
            'sort_order': order++,
          });
        }
        await db.insert('app_settings', <String, Object?>{
          'key': 'theme_mode',
          'value': 'dark',
        });
        await db.insert('app_settings', <String, Object?>{
          'key': 'onboarding_completed',
          'value': 'true',
        });
        final Map<int, Map<String, Object?>> rows = <int, Map<String, Object?>>{
          1: <String, Object?>{
            'category_id': 2,
            'category_source': 'manual',
            'ocr_text': 'receipt text',
            'search_text': 'receipt text',
          },
          2: <String, Object?>{
            'category_id': 5,
            'category_source': 'automatic',
            'ocr_text': 'ocr text 2',
            'search_text': 'ocr text 2',
          },
          3: <String, Object?>{
            'category_id': 7,
            'category_source': 'manual',
            'ocr_text': 'ocr text 3',
            'search_text': 'ocr text 3',
          },
          4: <String, Object?>{
            'category_id': 10,
            'category_source': 'automatic',
            'ocr_text': 'ocr text 4',
            'search_text': 'ocr text 4',
          },
          5: <String, Object?>{
            'category_id': 12,
            'category_source': 'manual',
            'ocr_text': 'ocr text 5',
            'search_text': 'ocr text 5',
          },
          6: <String, Object?>{
            'category_id': 100,
            'category_source': 'automatic',
            'ocr_text': 'ocr text 6',
            'search_text': 'ocr text 6',
          },
        };
        for (final MapEntry<int, Map<String, Object?>> entry in rows.entries) {
          final int id = entry.key;
          final int importedAt = DateTime.utc(2026, 1, 1, 8, id)
              .millisecondsSinceEpoch;
          await db.insert('screenshots', <String, Object?>{
            'id': id,
            'image_path': 'images/legacy_$id.png',
            'original_filename': 'legacy_$id.png',
            'search_filename': 'legacy_$id.png',
            ...entry.value,
            'ocr_status': 'recognized',
            'ocr_attempts': 1,
            'imported_at': importedAt,
            'updated_at': importedAt,
            'file_size_bytes': 100 + id,
            'lifecycle_status': 'ready',
          });
        }
      },
    ),
  );
  await old.close();
}
