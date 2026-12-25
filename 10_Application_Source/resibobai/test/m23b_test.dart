import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/resibo_database.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('M23-B retire custom categories (real SQLite FFI)', () {
    late Directory tempDir;

    setUpAll(() {
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
    });

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('resibobai_m23b_');
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('fresh v11 keeps eight built-ins and supports manual correction',
        () async {
      final String path = '${tempDir.path}/fresh.db';
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);
      expect(ResiboDatabase.schemaVersion, 11);
      final List<Category> categories = await db.categories();
      expect(categories.length, 8);
      expect(categories.last.id, Category.othersId);

      final int id = await db.createImporting(
        imagePath: 'images/a.png',
        originalFilename: 'a.png',
        importedAt: DateTime.utc(2026, 6, 1),
      );
      await db.markReady(id, 42, DateTime.utc(2026, 6, 1));
      final Screenshot fresh = (await db.getById(id))!;
      expect(fresh.legacyCategory, '');
      expect(fresh.searchLegacyCategory, '');
      await db.updateCategory(
        id,
        Category.shoppingId,
        manual: true,
        updatedAt: DateTime.utc(2026, 6, 2),
      );
      final Screenshot corrected = (await db.getById(id))!;
      expect(corrected.categoryId, Category.shoppingId);
      expect(corrected.categorySource, CategorySource.manual);

      await db.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      addTearDown(raw.close);
      final List<Map<String, Object?>> columns = await raw.rawQuery(
        'PRAGMA table_info(screenshots)',
      );
      final Set<String> names =
          columns.map((c) => c['name'] as String).toSet();
      expect(names, containsAll(<String>[
        'legacy_category',
        'search_legacy_category',
      ]));
      expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    });

    test('v10 → v11 migrates custom categories into folders and legacy metadata',
        () async {
      final String path = '${tempDir.path}/v10_to_v11.db';
      await _createV10Database(
        path,
        categories: _customCategories(),
        folders: <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'parent_id': null,
            'name': 'Existing',
            'name_key': 'existing',
            'created_at': 1000,
            'updated_at': 1000,
          },
        ],
        screenshots: <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'category_id': 100,
            'folder_id': null,
            'is_favorite': 1,
            'personal_note': 'keep note',
            'search_note': 'keep note',
            'ocr_text': 'receipt text one',
            'search_text': 'receipt text one',
          },
          <String, Object?>{
            'id': 2,
            'category_id': 100,
            'folder_id': 1,
            'ocr_text': 'receipt text two',
            'search_text': 'receipt text two',
          },
          <String, Object?>{
            'id': 3,
            'category_id': 102,
            'folder_id': null,
            'ocr_text': 'invoice text',
            'search_text': 'invoice text',
          },
          <String, Object?>{
            'id': 4,
            'category_id': Category.othersId,
            'folder_id': null,
            'ocr_text': 'other text',
            'search_text': 'other text',
          },
        ],
      );
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);

      // Only the eight built-ins remain.
      final List<Category> categories = await db.categories();
      expect(categories.length, 8);
      expect(categories.map((Category c) => c.id).toSet(), <int>{
        1, 2, 3, 4, 6, 8, 9, 11,
      });

      // Used custom categories become folders under "Migrated categories".
      final List<Folder> roots = await db.childFolders(null);
      expect(
        roots.map((Folder f) => f.name).toSet(),
        <String>{'Existing', 'Migrated categories'},
      );
      final Folder migratedRoot = roots.firstWhere(
        (Folder f) => f.name == 'Migrated categories',
      );
      final List<Folder> migratedChildren = await db.childFolders(
        migratedRoot.id,
      );
      // "Travel Plans" (id 101) had no screenshots, so it needs no folder.
      expect(
        migratedChildren.map((Folder f) => f.name).toSet(),
        <String>{'Invoices 2026', 'School'},
      );

      // Row 1 was Unfiled: it moves to Others, keeps metadata and gets a folder.
      final Screenshot row1 = (await db.getById(1))!;
      expect(row1.categoryId, Category.othersId);
      expect(row1.categorySource, CategorySource.manual);
      expect(row1.legacyCategory, 'School');
      expect(row1.searchLegacyCategory, 'school');
      expect(row1.isFavorite, isTrue);
      expect(row1.personalNote, 'keep note');
      expect(row1.ocrText, 'receipt text one');
      expect(row1.imagePath, 'images/shot_1.png');
      expect(row1.lifecycleStatus, LifecycleStatus.ready);
      final Folder school = migratedChildren.firstWhere(
        (Folder f) => f.name == 'School',
      );
      expect(row1.folderId, school.id);
      expect(
        (await db.folderPath(row1.folderId!)).map((Folder f) => f.name),
        <String>['Migrated categories', 'School'],
      );

      // Row 2 already had a folder: existing folder assignment is preserved.
      final Screenshot row2 = (await db.getById(2))!;
      expect(row2.categoryId, Category.othersId);
      expect(row2.categorySource, CategorySource.manual);
      expect(row2.legacyCategory, 'School');
      expect(row2.folderId, 1);
      expect((await db.getById(2))!.ocrText, 'receipt text two');

      // Row 3 moved to the other migrated folder.
      final Screenshot row3 = (await db.getById(3))!;
      expect(row3.categoryId, Category.othersId);
      expect(row3.legacyCategory, 'Invoices 2026');
      final List<Folder> invoicesPath = await db.folderPath(row3.folderId!);
      expect(invoicesPath.map((Folder f) => f.name), <String>[
        'Migrated categories',
        'Invoices 2026',
      ]);

      // Row 4 (already Others) is unchanged.
      final Screenshot row4 = (await db.getById(4))!;
      expect(row4.categoryId, Category.othersId);
      expect(row4.legacyCategory, '');
      expect(row4.folderId, isNull);

      // Former category names are searchable and combine with other filters.
      expect(await db.countSearchReady(normalizedQuery: 'school'), 2);
      expect(await db.countSearchReady(normalizedQuery: 'invoice'), 1);
      final List<Screenshot> favorites = await db.searchReady(
        normalizedQuery: 'school',
        favoritesOnly: true,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(favorites.map((Screenshot s) => s.id), <int>[1]);
      expect(
        await db.countSearchReady(
          normalizedQuery: 'receipt',
          folderId: migratedRoot.id,
          includeDescendantFolders: true,
        ),
        1,
      );
      expect(await db.countReady(folderId: 1), 1);

      // Reopen keeps v11 data; foreign keys stay clean.
      await db.close();
      final ResiboDatabase reopened = ResiboDatabase(databasePathOverride: path);
      await reopened.open();
      addTearDown(reopened.close);
      expect((await reopened.getById(1))!.legacyCategory, 'School');
      expect((await reopened.getById(1))!.folderId, school.id);
      expect((await reopened.categories()).length, 8);
      await reopened.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      addTearDown(raw.close);
      expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(
        (await raw.rawQuery('PRAGMA user_version')).single.values.first,
        ResiboDatabase.schemaVersion,
      );
    });

    test('v11 migration reuses existing "Migrated categories" folders safely',
        () async {
      final String path = '${tempDir.path}/existing_folders.db';
      await _createV10Database(
        path,
        categories: _customCategories(),
        folders: <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'parent_id': null,
            'name': 'Migrated categories',
            'name_key': 'migrated categories',
            'created_at': 1000,
            'updated_at': 1000,
          },
          <String, Object?>{
            'id': 2,
            'parent_id': 1,
            'name': 'School',
            'name_key': 'school',
            'created_at': 1000,
            'updated_at': 2000,
          },
          <String, Object?>{
            'id': 3,
            'parent_id': null,
            'name': 'Work',
            'name_key': 'work',
            'created_at': 1000,
            'updated_at': 1000,
          },
        ],
        screenshots: <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'category_id': 100,
            'folder_id': null,
            'ocr_text': 'school unfiled',
            'search_text': 'school unfiled',
          },
          <String, Object?>{
            'id': 2,
            'category_id': 100,
            'folder_id': 3,
            'ocr_text': 'school in work',
            'search_text': 'school in work',
          },
        ],
      );
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);

      // No folders were added, renamed or overwritten.
      final List<Folder> all = await db.allFolders();
      expect(all.length, 3);
      expect(all.map((Folder f) => f.name).toSet(), <String>{
        'Migrated categories',
        'School',
        'Work',
      });
      expect(
        all.firstWhere((Folder f) => f.id == 2).updatedAt,
        DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
      );
      expect((await db.getById(1))!.folderId, 2);
      expect((await db.getById(2))!.folderId, 3);
      expect((await db.getById(1))!.categoryId, Category.othersId);
      expect((await db.getById(1))!.legacyCategory, 'School');
    });
  });
}

List<Map<String, Object?>> _customCategories() => <Map<String, Object?>>[
  for (final Category seed in Category.seeds)
    <String, Object?>{
      'id': seed.id,
      'name': seed.name,
      'name_key': seed.name.toLowerCase(),
      'is_builtin': 1,
      'sort_order': seed.sortOrder,
    },
  <String, Object?>{
    'id': 100,
    'name': 'School',
    'name_key': 'school',
    'is_builtin': 0,
    'sort_order': 9,
  },
  <String, Object?>{
    'id': 101,
    'name': 'Travel Plans',
    'name_key': 'travel plans',
    'is_builtin': 0,
    'sort_order': 10,
  },
  <String, Object?>{
    'id': 102,
    'name': 'Invoices 2026',
    'name_key': 'invoices 2026',
    'is_builtin': 0,
    'sort_order': 11,
  },
];

Future<void> _createV10Database(
  String path, {
  required List<Map<String, Object?>> categories,
  required List<Map<String, Object?>> folders,
  required List<Map<String, Object?>> screenshots,
}) async {
  final Database old = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 10,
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
        // v10 screenshots: same as v11 except the legacy metadata columns.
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
        await db.execute(
          'CREATE UNIQUE INDEX idx_folders_sibling_name_key '
          'ON folders(COALESCE(parent_id, 0), name_key)',
        );
        await db.execute(
          'CREATE INDEX idx_folders_parent_id ON folders(parent_id)',
        );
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
        await db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE recent_searches (
            id INTEGER PRIMARY KEY,
            query_key TEXT NOT NULL UNIQUE,
            display_query TEXT NOT NULL,
            last_used_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_screenshots_category_id ON screenshots(category_id)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_folder_id ON screenshots(folder_id)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_imported_at ON screenshots(imported_at)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_ocr_status ON screenshots(ocr_status)',
        );
        for (final Map<String, Object?> category in categories) {
          await db.insert('categories', category);
        }
        for (final Map<String, Object?> folder in folders) {
          await db.insert('folders', folder);
        }
        for (final Map<String, Object?> screenshot in screenshots) {
          final int id = screenshot['id'] as int;
          await db.insert('screenshots', <String, Object?>{
            'image_path': 'images/shot_$id.png',
            'original_filename': 'shot_$id.png',
            'search_filename': 'shot_$id.png',
            'category_source': 'automatic',
            'ocr_status': 'recognized',
            'ocr_attempts': 1,
            'imported_at': 1770000000000 + id,
            'updated_at': 1770000000000 + id,
            'file_size_bytes': 100 + id,
            'lifecycle_status': 'ready',
            ...screenshot,
          });
        }
      },
    ),
  );
  await old.close();
}
