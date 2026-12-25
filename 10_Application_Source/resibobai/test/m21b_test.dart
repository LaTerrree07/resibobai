import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/core/utils/folder_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/resibo_database.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_repository.dart';

Screenshot _shot(
  int id, {
  int? folderId,
  int categoryId = Category.othersId,
  bool favorite = false,
  String note = '',
  String? ocrText,
}) => Screenshot(
  id: id,
  imagePath: 'images/shot_$id.png',
  originalFilename: 'shot_$id.png',
  categoryId: categoryId,
  categorySource: CategorySource.manual,
  folderId: folderId,
  ocrText: ocrText ?? 'synthetic text $id',
  searchText: normalizeText(ocrText ?? 'synthetic text $id'),
  ocrStatus: OcrStatus.recognized,
  ocrErrorCode: null,
  ocrAttempts: 1,
  importedAt: DateTime.utc(2026, 3, 1, 8, id),
  updatedAt: DateTime.utc(2026, 3, 1, 8, id),
  fileSizeBytes: 128,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename('shot_$id.png'),
  personalNote: note,
  searchNote: normalizeText(note),
  isFavorite: favorite,
);

void main() {
  group('Folder rules', () {
    test('validates trim, length and control characters', () {
      expect(validateFolderName('  School  '), isNull);
      expect(validateFolderName('   '), isNotNull);
      expect(validateFolderName(''), isNotNull);
      expect(validateFolderName('a' * 50), isNull);
      expect(validateFolderName('a' * 51), isNotNull);
      expect(validateFolderName('bad\nname'), isNotNull);
      expect(validateFolderName('bad\u0007name'), isNotNull);
      expect(folderNameKeyFor('  Work   Stuff '), 'work stuff');
      expect(maxFolderDepth, 5);
    });
  });

  group('In-memory folder repository contract', () {
    test('create, trim, duplicate sibling rules and root uniqueness', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: '  Work  ');
      expect(work.name, 'Work');
      expect(work.parentId, isNull);
      // Case-insensitive duplicate at root is rejected.
      expect(
        () => repo.createFolder(name: 'work'),
        throwsA(isA<StateError>()),
      );
      // Identical names are allowed under different parents.
      final Folder rootA = await repo.createFolder(name: 'Personal');
      final Folder rootB = await repo.createFolder(name: 'Archive');
      final Folder a = await repo.createFolder(name: 'Work', parentId: rootA.id);
      final Folder b = await repo.createFolder(name: 'work', parentId: rootB.id);
      expect(a.name, 'Work');
      expect(b.name, 'work');
      // Duplicate under the same parent is rejected.
      expect(
        () => repo.createFolder(name: ' WORK ', parentId: rootA.id),
        throwsA(isA<StateError>()),
      );
      expect(
        (await repo.childFolders(null)).map((f) => f.name).toList(),
        <String>['Archive', 'Personal', 'Work'],
      );
      expect(
        (await repo.childFolders(rootA.id)).map((f) => f.name).toList(),
        <String>['Work'],
      );
      // Blank, long and control-character names are rejected.
      expect(() => repo.createFolder(name: '  '), throwsA(isA<StateError>()));
      expect(
        () => repo.createFolder(name: 'a' * 51),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.createFolder(name: 'tab\tname'),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.createFolder(name: 'child', parentId: 999),
        throwsA(isA<StateError>()),
      );
      // Rename validation and duplicate sibling rejection.
      expect(
        () => repo.renameFolder(work.id, ''),
        throwsA(isA<StateError>()),
      );
      await repo.renameFolder(work.id, 'Office');
      expect((await repo.childFolders(null)).any((f) => f.name == 'Office'),
          isTrue);
      expect(
        () => repo.renameFolder(work.id, 'archive'),
        throwsA(isA<StateError>()),
      );
    });

    test('supports five levels, rejects sixth and returns breadcrumb paths',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      Folder parent = await repo.createFolder(name: 'L1');
      final List<Folder> chain = <Folder>[parent];
      for (int level = 2; level <= maxFolderDepth; level++) {
        parent = await repo.createFolder(
          name: 'L$level',
          parentId: parent.id,
        );
        chain.add(parent);
      }
      expect(
        () => repo.createFolder(name: 'L6', parentId: parent.id),
        throwsA(isA<StateError>()),
      );
      final List<Folder> path = await repo.folderPath(chain.last.id);
      expect(path.map((f) => f.name).toList(), <String>[
        'L1',
        'L2',
        'L3',
        'L4',
        'L5',
      ]);
      expect(await repo.folderPath(999), isEmpty);
      expect(await repo.folderSubtreeIds(chain.first.id), <int>[
        for (final Folder f in chain) f.id,
      ]);
    });

    test('moving folders rejects cycles, depth overflow and conflicts',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder a = await repo.createFolder(name: 'A');
      final Folder b = await repo.createFolder(name: 'B', parentId: a.id);
      final Folder c = await repo.createFolder(name: 'C', parentId: b.id);
      final Folder other = await repo.createFolder(name: 'Other');
      // Self and descendant moves are rejected.
      expect(
        () => repo.moveFolder(a.id, a.id),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.moveFolder(a.id, c.id),
        throwsA(isA<StateError>()),
      );
      expect(
        () => repo.folderMoveConflicts(a.id, c.id),
        throwsA(isA<StateError>()),
      );
      // Depth: a 3-level chain moved under L2 becomes 5 (allowed); under L3
      // becomes 6 (rejected).
      final Folder l1 = await repo.createFolder(name: 'L1');
      final Folder l2 = await repo.createFolder(name: 'L2', parentId: l1.id);
      final Folder l3 = await repo.createFolder(name: 'L3', parentId: l2.id);
      expect(
        () => repo.moveFolder(a.id, l3.id),
        throwsA(isA<StateError>()),
      );
      await repo.moveFolder(a.id, l2.id);
      expect((await repo.folderPath(c.id)).map((f) => f.name).toList(),
          <String>['L1', 'L2', 'A', 'B', 'C']);
      // Conflict: the destination parent already has "Other"; moving another
      // folder titled Other there is rejected before modification.
      final Folder group = await repo.createFolder(name: 'Group');
      await repo.createFolder(name: 'Other', parentId: group.id);
      final Folder holder = await repo.createFolder(name: 'Holder');
      final Folder other2 = await repo.createFolder(
        name: 'Other',
        parentId: holder.id,
      );
      expect(await repo.folderMoveConflicts(other2.id, group.id),
          <String>['Other']);
      expect(
        () => repo.moveFolder(other2.id, group.id),
        throwsA(isA<FolderConflictException>()),
      );
      expect((await repo.childFolders(group.id)).single.name, 'Other');
      expect((await repo.childFolders(holder.id)).single.id, other2.id);
      await repo.moveFolder(other2.id, other.id);
      expect((await repo.folderPath(other2.id)).last.parentId, other.id);
    });

    test('delete moves direct content to parent and preserves deeper data',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder root = await repo.createFolder(name: 'Root');
      final Folder child = await repo.createFolder(
        name: 'Child',
        parentId: root.id,
      );
      final Folder grand = await repo.createFolder(
        name: 'Grand',
        parentId: child.id,
      );
      repo.addForTest(_shot(1, folderId: root.id, favorite: true, note: 'n1'));
      repo.addForTest(_shot(2, folderId: child.id, categoryId: Category.notesId));
      repo.addForTest(_shot(3, folderId: grand.id));
      final FolderCounts counts = await repo.folderCounts(root.id);
      expect(counts.directScreenshots, 1);
      expect(counts.recursiveScreenshots, 3);
      expect(counts.directSubfolders, 1);
      expect(counts.recursiveSubfolders, 2);
      expect(await repo.unfiledCount(), 0);
      // Top-level folder deletion sends direct screenshots to Unfiled and
      // direct subfolders to the root; deeper descendants stay intact.
      final FolderDeleteResult result = await repo.deleteFolder(
        root.id,
        now: DateTime.utc(2026, 3, 2),
      );
      expect(result.movedScreenshots, 1);
      expect(result.movedSubfolders, 1);
      expect(result.destinationParentId, isNull);
      expect((await repo.getById(1))!.folderId, isNull);
      expect((await repo.getById(1))!.isFavorite, isTrue);
      expect((await repo.getById(1))!.personalNote, 'n1');
      expect((await repo.getById(2))!.folderId, child.id);
      expect((await repo.getById(3))!.folderId, grand.id);
      expect((await repo.folderPath(grand.id)).map((f) => f.name).toList(),
          <String>['Child', 'Grand']);
      expect(await repo.unfiledCount(), 1);
      // Nested deletion moves direct screenshots/subfolders to the parent.
      final FolderDeleteResult deleteChild = await repo.deleteFolder(child.id);
      expect(deleteChild.movedScreenshots, 1);
      expect(deleteChild.movedSubfolders, 1);
      expect((await repo.getById(2))!.folderId, isNull);
      expect((await repo.folderPath(grand.id)).map((f) => f.name).toList(),
          <String>['Grand']);
      expect(repo.rows.length, 3);
      // Delete conflict is detected before any modification: deleting Source
      // would move its child Shared into Dest, which already has Shared.
      final Folder destination = await repo.createFolder(name: 'Dest');
      final Folder source = await repo.createFolder(
        name: 'Source',
        parentId: destination.id,
      );
      await repo.createFolder(name: 'Shared', parentId: destination.id);
      final Folder moving = await repo.createFolder(
        name: 'Shared',
        parentId: source.id,
      );
      final Folder stays = await repo.createFolder(
        name: 'Stays',
        parentId: source.id,
      );
      repo.addForTest(_shot(4, folderId: moving.id));
      expect(await repo.folderDeleteConflicts(source.id), <String>['Shared']);
      expect(
        () => repo.deleteFolder(source.id),
        throwsA(isA<FolderConflictException>()),
      );
      expect(await repo.folderPath(stays.id), isNotEmpty);
      expect((await repo.childFolders(source.id)).length, 2);
      expect((await repo.getById(4))!.folderId, moving.id);
    });

    test('assign/remove/batch move keeps metadata and rejects missing rows',
        () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder folder = await repo.createFolder(name: 'Bills');
      repo.addForTest(
        _shot(1, favorite: true, note: 'keep note', categoryId: Category.receiptsId),
      );
      repo.addForTest(_shot(2));
      repo.addForTest(
        _shot(
          3,
        ).copyWith(lifecycleStatus: LifecycleStatus.importing),
      );
      await repo.moveScreenshotToFolder(1, folder.id);
      final Screenshot moved = (await repo.getById(1))!;
      expect(moved.folderId, folder.id);
      expect(moved.isFavorite, isTrue);
      expect(moved.personalNote, 'keep note');
      expect(moved.categoryId, Category.receiptsId);
      expect(moved.originalFilename, 'shot_1.png');
      expect(moved.imagePath, 'images/shot_1.png');
      expect(await repo.unfiledCount(), 1);
      expect(await repo.moveScreenshotsToFolder(<int>[2, 3, 404], folder.id), 1);
      expect((await repo.getById(2))!.folderId, folder.id);
      expect((await repo.getById(3))!.folderId, isNull);
      expect(await repo.folderCounts(folder.id), const FolderCounts(
        folderId: 1,
        directScreenshots: 2,
        recursiveScreenshots: 2,
        directSubfolders: 0,
        recursiveSubfolders: 0,
      ));
      await repo.removeScreenshotFromFolder(1, updatedAt: DateTime.utc(2026, 4, 1));
      expect((await repo.getById(1))!.folderId, isNull);
      // Only ready rows count: row 3 is still importing.
      expect(await repo.unfiledCount(), 1);
      await expectLater(
        () => repo.moveScreenshotToFolder(1, 999),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        () => repo.moveScreenshotToFolder(3, folder.id),
        throwsA(isA<StateError>()),
      );
    });

    test('folder scoped queries combine with filters and descendants', () async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder parent = await repo.createFolder(name: 'Parent');
      final Folder child = await repo.createFolder(
        name: 'Child',
        parentId: parent.id,
      );
      repo.addForTest(_shot(1, folderId: parent.id, favorite: true, ocrText: 'payment one'));
      repo.addForTest(_shot(2, folderId: child.id, ocrText: 'payment two'));
      repo.addForTest(_shot(3, ocrText: 'payment unfiled'));
      final List<Screenshot> direct = await repo.readyScreenshots(
        folderId: parent.id,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(direct.map((s) => s.id), <int>[1]);
      expect(
        await repo.countReady(folderId: parent.id, includeDescendantFolders: true),
        2,
      );
      final List<Screenshot> scoped = await repo.searchReady(
        normalizedQuery: 'payment',
        folderId: parent.id,
        includeDescendantFolders: true,
        favoritesOnly: false,
        sort: LibrarySortOrder.newestFirst,
        limit: 30,
        offset: 0,
      );
      expect(scoped.map((s) => s.id).toSet(), <int>{1, 2});
      expect(
        await repo.countSearchReady(
          normalizedQuery: 'payment',
          folderId: parent.id,
          includeDescendantFolders: true,
        ),
        2,
      );
      expect(
        await repo.countReady(unfiledOnly: true),
        1,
      );
      await expectLater(
        () => repo.countReady(folderId: parent.id, unfiledOnly: true),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('Actual SQLite (host FFI) schema v10', () {
    late Directory tempDir;

    setUpAll(() {
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
    });

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('resibobai_m21b_');
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('fresh install creates folders, folder_id, indexes and FK', () async {
      final String path = '${tempDir.path}/fresh.db';
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);
      expect(ResiboDatabase.schemaVersion, 12);
      expect((await db.categories()).length, 8);
      final Folder root = await db.createFolder(name: 'Root');
      final Folder child = await db.createFolder(
        name: 'Child',
        parentId: root.id,
      );
      final int id = await db.createImporting(
        imagePath: 'images/fresh.png',
        originalFilename: 'fresh.png',
        importedAt: DateTime.utc(2026, 5, 1),
      );
      await db.markReady(id, 42, DateTime.utc(2026, 5, 1));
      await db.moveScreenshotToFolder(id, child.id);
      final Screenshot row = (await db.getById(id))!;
      expect(row.folderId, child.id);
      expect(row.originalFilename, 'fresh.png');
      expect(await db.folderCounts(root.id), FolderCounts(
        folderId: root.id,
        directScreenshots: 0,
        recursiveScreenshots: 1,
        directSubfolders: 1,
        recursiveSubfolders: 1,
      ));
      // Folder-scoped SQL filters.
      expect(await db.countReady(folderId: root.id), 0);
      expect(
        await db.countReady(folderId: root.id, includeDescendantFolders: true),
        1,
      );
      expect(await db.countReady(unfiledOnly: true), 0);
      expect((await db.folderPath(child.id)).map((f) => f.name).toList(),
          <String>['Root', 'Child']);
      // Unique sibling names are also enforced by SQLite itself.
      await expectLater(
        () => db.createFolder(name: 'ROOT'),
        throwsA(isA<StateError>()),
      );
      // Foreign key rejects a direct invalid folder reference.
      await expectLater(
        () => db.moveScreenshotToFolder(id, 999),
        throwsA(isA<StateError>()),
      );
      // Deleting a folder keeps the screenshot and moves it to Unfiled.
      final FolderDeleteResult deleted = await db.deleteFolder(root.id);
      expect(deleted.movedSubfolders, 1);
      expect((await db.getById(id))!.folderId, child.id);
      await db.deleteFolder(child.id);
      expect((await db.getById(id))!.folderId, isNull);
      expect((await db.getById(id))!.originalFilename, 'fresh.png');
      expect((await db.getById(id))!.lifecycleStatus, LifecycleStatus.ready);
      // Inspect the real SQLite schema after closing the app connection.
      await db.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      final List<Map<String, Object?>> columns = await raw.rawQuery(
        'PRAGMA table_info(screenshots)',
      );
      expect(columns.any((c) => c['name'] == 'folder_id'), isTrue);
      final List<Map<String, Object?>> tables = await raw.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      expect(tables.any((t) => t['name'] == 'folders'), isTrue);
      final List<Map<String, Object?>> indexes = await raw.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name IN ('folders', 'screenshots')",
      );
      final Set<String> indexNames = indexes
          .map((i) => i['name'] as String)
          .toSet();
      expect(
        indexNames,
        containsAll(<String>[
          'idx_folders_sibling_name_key',
          'idx_folders_parent_id',
          'idx_screenshots_folder_id',
        ]),
      );
      await raw.close();
    });

    test('upgrades a real v9 database without losing data', () async {
      final String path = '${tempDir.path}/upgrade_v9.db';
      await _createV9Database(path);
      final ResiboDatabase db = ResiboDatabase(databasePathOverride: path);
      await db.open();
      addTearDown(db.close);
      // v11 retires the custom category and keeps only the 8 built-ins.
      expect((await db.categories()).length, 8);
      final Screenshot row = (await db.getById(1))!;
      expect(row.folderId, isNull);
      expect(row.originalFilename, 'legacy.png');
      expect(row.categoryId, Category.receiptsId);
      expect(row.isFavorite, isTrue);
      expect(row.personalNote, 'legacy note');
      expect(row.ocrText, 'legacy ocr');
      // v12 keeps former tag names as searchable legacy metadata.
      expect(row.legacyTags, 'tax');
      expect(row.searchLegacyTags, 'tax');
      final Folder created = await db.createFolder(name: 'Imported');
      await db.moveScreenshotToFolder(1, created.id);
      expect((await db.getById(1))!.folderId, created.id);
      expect(await db.unfiledCount(), 0);
      // Reopen with the same database: schema stays v10 and data persists.
      await db.close();
      final ResiboDatabase reopened = ResiboDatabase(databasePathOverride: path);
      await reopened.open();
      addTearDown(reopened.close);
      expect((await reopened.getById(1))!.folderId, created.id);
      expect((await reopened.childFolders(null)).single.name, 'Imported');
      await reopened.close();
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      final List<Map<String, Object?>> fk = await raw.rawQuery(
        'PRAGMA foreign_key_check',
      );
      expect(fk, isEmpty);
      await raw.close();
    });
  });
}

Future<void> _createV9Database(String path) async {
  final Database old = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 9,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL UNIQUE,
            name_key TEXT NOT NULL,
            is_builtin INTEGER NOT NULL DEFAULT 1
              CHECK (is_builtin IN (0, 1)),
            sort_order INTEGER NOT NULL
          )
        ''');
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
            display_name TEXT,
            search_display_name TEXT NOT NULL DEFAULT '',
            is_favorite INTEGER NOT NULL DEFAULT 0
              CHECK (is_favorite IN (0, 1)),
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
          'CREATE UNIQUE INDEX idx_categories_name_key ON categories(name_key)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_category_id ON screenshots(category_id)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_imported_at ON screenshots(imported_at)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_ocr_status ON screenshots(ocr_status)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshots_content_sha256 ON screenshots(content_sha256)',
        );
        await db.execute(
          'CREATE UNIQUE INDEX idx_tags_name_key ON tags(name_key)',
        );
        await db.execute(
          'CREATE INDEX idx_screenshot_tags_tag ON screenshot_tags(tag_id)',
        );
        await db.execute(
          'CREATE INDEX idx_recent_searches_last_used ON recent_searches(last_used_at DESC)',
        );
        final List<Category> seeds = <Category>[
          const Category(id: 1, name: 'Chats', sortOrder: 1),
          const Category(id: 2, name: 'Receipts', sortOrder: 2),
          const Category(id: 3, name: 'Work & Study', sortOrder: 3),
          const Category(id: 4, name: 'Notes', sortOrder: 4),
          const Category(id: 8, name: 'Gaming', sortOrder: 5),
          const Category(id: 9, name: 'Shopping', sortOrder: 6),
          const Category(id: 11, name: 'Social Media', sortOrder: 7),
          const Category(id: 6, name: 'Others', sortOrder: 8),
        ];
        for (final Category c in seeds) {
          await db.insert('categories', <String, Object?>{
            'id': c.id,
            'name': c.name,
            'name_key': normalizeText(c.name),
            'is_builtin': 1,
            'sort_order': c.sortOrder,
          });
        }
        await db.insert('categories', <String, Object?>{
          'id': 100,
          'name': 'Memes',
          'name_key': 'memes',
          'is_builtin': 0,
          'sort_order': 9,
        });
        await db.insert('app_settings', <String, Object?>{
          'key': 'onboarding_completed',
          'value': 'true',
        });
        await db.insert('screenshots', <String, Object?>{
          'id': 1,
          'image_path': 'images/legacy.png',
          'original_filename': 'legacy.png',
          'category_id': 2,
          'category_source': 'manual',
          'ocr_text': 'legacy ocr',
          'search_text': 'legacy ocr',
          'search_filename': 'legacy.png',
          'is_favorite': 1,
          'personal_note': 'legacy note',
          'search_note': 'legacy note',
          'content_sha256': 'abc',
          'ocr_status': 'recognized',
          'ocr_attempts': 1,
          'imported_at': 1770000000000,
          'updated_at': 1770000000000,
          'file_size_bytes': 99,
          'lifecycle_status': 'ready',
        });
        await db.insert('tags', <String, Object?>{
          'id': 1,
          'name': 'tax',
          'name_key': 'tax',
        });
        await db.insert('screenshot_tags', <String, Object?>{
          'screenshot_id': 1,
          'tag_id': 1,
        });
      },
    ),
  );
  await old.close();
}
