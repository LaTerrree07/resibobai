import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/search_view_model.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/resibo_database.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

void main() {
  sqfliteFfiInit();
  sqflite.databaseFactory = databaseFactoryFfi;

  group('M23-C retire custom tags (real SQLite FFI)', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('resibobai_m23c_');
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('fresh v12 has legacy tag columns and no active tag tables need',
        () async {
      final String path = '${tempDir.path}/fresh.db';
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);
      expect(ResiboDatabase.schemaVersion, 12);
      final int id = await db.createImporting(
        imagePath: 'images/a.png',
        originalFilename: 'a.png',
        importedAt: DateTime.utc(2026, 5, 1),
      );
      await db.markReady(id, 10, DateTime.utc(2026, 5, 1));
      final Screenshot row = (await db.getById(id))!;
      expect(row.legacyTags, '');
      expect(row.searchLegacyTags, '');
      await db.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      addTearDown(raw.close);
      expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    });

    test('v11 → v12 keeps tags and links as searchable legacy metadata',
        () async {
      final String path = '${tempDir.path}/v11.db';
      await _createV11Database(path);
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);

      // Former tag names are preserved in order and searchable.
      final Screenshot first = (await db.getById(1))!;
      expect(first.legacyTags, 'Receipt, Tax 2026');
      expect(first.searchLegacyTags, 'receipt tax 2026');
      expect(first.personalNote, 'keep my note');
      expect(first.ocrText, 'receipt alpha');
      expect(first.folderId, 1);
      expect(first.isFavorite, isTrue);
      expect(
        first.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(5000, isUtc: true),
      );
      final Screenshot second = (await db.getById(2))!;
      expect(second.legacyTags, '');
      expect(second.searchLegacyTags, '');
      final Screenshot third = (await db.getById(3))!;
      expect(third.legacyTags, 'urgent');
      expect(third.searchLegacyTags, 'urgent');

      // Existing tag rows and associations are not discarded.
      await db.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      addTearDown(raw.close);
      final List<Map<String, Object?>> tags = await raw.query('tags');
      final List<Map<String, Object?>> links = await raw.query(
        'screenshot_tags',
      );
      expect(tags, hasLength(3));
      expect(links, hasLength(3));
      await raw.close();

      // Legacy tag search works through SQL, including combined filters.
      final ResiboDatabase reopened = ResiboDatabase(databasePathOverride: path);
      await reopened.open();
      addTearDown(reopened.close);
      expect(
        await reopened.countSearchReady(normalizedQuery: 'tax 2026'),
        1,
      );
      final List<Screenshot> scoped = await reopened.searchReady(
        normalizedQuery: 'tax 2026',
        categoryId: Category.receiptsId,
        favoritesOnly: true,
        folderId: 1,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(scoped.map((Screenshot s) => s.id), <int>[1]);
      expect(scoped.single.matchedTagName, 'Tax 2026');
      expect(
        await reopened.countSearchReady(normalizedQuery: 'urgent', folderId: 1),
        1,
      );
      final List<Screenshot> urgent = await reopened.searchReady(
        normalizedQuery: 'urgent',
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(urgent.single.id, 3);
      expect(urgent.single.matchedTagName, 'urgent');
      expect(
        await reopened.countSearchReady(
          normalizedQuery: 'receipt',
          favoritesOnly: true,
        ),
        1,
      );
    });
  });

  group('M23-C legacy tag search (in-memory repository)', () {
    test('SearchViewModel finds legacy tags with filters and matched name',
        () async {
      final FakeSettingsRepository sRepo = FakeSettingsRepository();
      final SettingsController settings = SettingsController(sRepo);
      await settings.load();
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(id: 1, folderId: 1, favorite: true),
          _shot(id: 2),
        ],
      );
      final Folder folder = await repo.createFolder(name: 'Work');
      await repo.moveScreenshotToFolder(1, folder.id, updatedAt: DateTime.utc(2026, 5, 1));
      final SearchViewModel vm = SearchViewModel(
        repository: repo,
        settings: settings,
        debounce: Duration.zero,
      );
      addTearDown(vm.dispose);
      vm.setQuery('tax');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 1);
      expect(vm.results.single.id, 1);
      expect(vm.results.single.matchedTagName, 'Tax 2026');
      expect(vm.results.single.legacyTags, 'Receipt, Tax 2026');

      await vm.selectFolder(folder.id);
      await vm.selectFavoritesOnly(true);
      await vm.selectCategory(Category.receiptsId);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.results.map((Screenshot s) => s.id), <int>[1]);
      await vm.clearAllFilters();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.total, 1);
      expect(vm.normalizedQuery, 'tax');
    });
  });
}

Screenshot _shot({required int id, int? folderId, bool favorite = false}) {
  const String name = 'legacy_tag.png';
  return Screenshot(
    id: id,
    imagePath: 'images/${id}_$name',
    originalFilename: name,
    categoryId: Category.receiptsId,
    categorySource: CategorySource.automatic,
    folderId: folderId,
    ocrText: 'tagged',
    searchText: 'tagged',
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 5, 1, 8, id),
    updatedAt: DateTime.utc(2026, 5, 1, 8, id),
    fileSizeBytes: 10,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: name,
    isFavorite: favorite,
    legacyTags: id == 1 ? 'Receipt, Tax 2026' : '',
    searchLegacyTags: id == 1 ? 'receipt tax 2026' : '',
  );
}

Future<void> _createV11Database(String path) async {
  final Database old = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 11,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL UNIQUE,
            name_key TEXT NOT NULL,
            is_builtin INTEGER NOT NULL DEFAULT 1 CHECK (is_builtin IN (0, 1)),
            sort_order INTEGER NOT NULL
          )
        ''');
        // v11 screenshots: same as v12 except the legacy tag columns.
        await db.execute('''
          CREATE TABLE screenshots (
            id INTEGER PRIMARY KEY,
            image_path TEXT NOT NULL UNIQUE,
            original_filename TEXT NOT NULL,
            category_id INTEGER NOT NULL DEFAULT 6 REFERENCES categories(id),
            category_source TEXT NOT NULL DEFAULT 'automatic'
              CHECK (category_source IN ('automatic', 'manual')),
            folder_id INTEGER REFERENCES folders(id) ON DELETE SET NULL,
            ocr_text TEXT NOT NULL DEFAULT '',
            search_text TEXT NOT NULL DEFAULT '',
            search_filename TEXT NOT NULL DEFAULT '',
            display_name TEXT,
            search_display_name TEXT NOT NULL DEFAULT '',
            is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1)),
            personal_note TEXT NOT NULL DEFAULT '',
            search_note TEXT NOT NULL DEFAULT '',
            content_sha256 TEXT,
            legacy_category TEXT NOT NULL DEFAULT '',
            search_legacy_category TEXT NOT NULL DEFAULT '',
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
          CREATE TABLE folders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            parent_id INTEGER REFERENCES folders(id) ON DELETE SET NULL,
            name TEXT NOT NULL,
            name_key TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE tags (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            name_key TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE screenshot_tags (
            screenshot_id INTEGER NOT NULL REFERENCES screenshots(id) ON DELETE CASCADE,
            tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
            PRIMARY KEY (screenshot_id, tag_id)
          )
        ''');
        for (final Category seed in Category.seeds) {
          await db.insert('categories', <String, Object?>{
            'id': seed.id,
            'name': seed.name,
            'name_key': seed.name.toLowerCase(),
            'is_builtin': 1,
            'sort_order': seed.sortOrder,
          });
        }
        await db.insert('folders', <String, Object?>{
          'id': 1,
          'parent_id': null,
          'name': 'Work',
          'name_key': 'work',
          'created_at': 1000,
          'updated_at': 1000,
        });
        await db.insert('screenshots', <String, Object?>{
          'id': 1,
          'image_path': 'images/1.png',
          'original_filename': '1.png',
          'category_id': Category.receiptsId,
          'folder_id': 1,
          'ocr_text': 'receipt alpha',
          'search_text': 'receipt alpha',
          'search_filename': '1.png',
          'is_favorite': 1,
          'personal_note': 'keep my note',
          'search_note': 'keep my note',
          'ocr_status': 'recognized',
          'ocr_attempts': 1,
          'imported_at': 4000,
          'updated_at': 5000,
          'file_size_bytes': 101,
          'lifecycle_status': 'ready',
        });
        await db.insert('screenshots', <String, Object?>{
          'id': 2,
          'image_path': 'images/2.png',
          'original_filename': '2.png',
          'category_id': Category.othersId,
          'ocr_text': 'misc beta',
          'search_text': 'misc beta',
          'search_filename': '2.png',
          'ocr_status': 'recognized',
          'ocr_attempts': 1,
          'imported_at': 4001,
          'updated_at': 5001,
          'file_size_bytes': 102,
          'lifecycle_status': 'ready',
        });
        await db.insert('screenshots', <String, Object?>{
          'id': 3,
          'image_path': 'images/3.png',
          'original_filename': '3.png',
          'category_id': Category.receiptsId,
          'folder_id': 1,
          'ocr_text': 'third gamma',
          'search_text': 'third gamma',
          'search_filename': '3.png',
          'ocr_status': 'recognized',
          'ocr_attempts': 1,
          'imported_at': 4002,
          'updated_at': 5002,
          'file_size_bytes': 103,
          'lifecycle_status': 'ready',
        });
        await db.insert('tags', <String, Object?>{
          'id': 1,
          'name': 'Receipt',
          'name_key': 'receipt',
        });
        await db.insert('tags', <String, Object?>{
          'id': 2,
          'name': 'Tax 2026',
          'name_key': 'tax 2026',
        });
        await db.insert('tags', <String, Object?>{
          'id': 3,
          'name': 'urgent',
          'name_key': 'urgent',
        });
        await db.insert('screenshot_tags', <String, Object?>{
          'screenshot_id': 1,
          'tag_id': 1,
        });
        await db.insert('screenshot_tags', <String, Object?>{
          'screenshot_id': 1,
          'tag_id': 2,
        });
        await db.insert('screenshot_tags', <String, Object?>{
          'screenshot_id': 3,
          'tag_id': 3,
        });
      },
    ),
  );
  await old.close();
}
