import 'package:flutter/foundation.dart' hide Category;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/utils/category_rules.dart';
import '../../core/utils/folder_rules.dart';
import '../../core/utils/text_normalizer.dart';
import '../models/app_enums.dart';
import '../models/folder_models.dart';
import '../models/recent_search.dart';
import '../models/screenshot.dart';
import '../models/settings_models.dart';
import '../models/tag.dart';
import '../repositories/screenshot_repository.dart';
import '../repositories/search_history_repository.dart';
import '../repositories/settings_repository.dart';

/// SQLite schema v1 for `resibobai.db`. Also implements settings storage.
///
/// Design choices recorded for M04:
/// - Added derived `search_filename` column in fresh v1 so filename search
///   uses bound `instr` on a Dart-normalized value (no ASCII-only SQLite
///   `lower()`).
/// - Times stored as UTC Unix milliseconds. Archive paths are relative
///   (`images/...`). Image bytes are never stored in the database.
/// - Migrations are versioned; no destructive reset is ever performed.
class ResiboDatabase extends ChangeNotifier
    implements
        ScreenshotRepository,
        SettingsRepository,
        SearchHistoryRepository {
  ResiboDatabase({this.databasePathOverride});

  static const String databaseName = 'resibobai.db';
  static const int schemaVersion = 11;
  static const String _screenshots = 'screenshots';
  static const String _folders = 'folders';
  static const String _categories = 'categories';
  static const String _settings = 'app_settings';
  static const String _recentSearches = 'recent_searches';
  static const String _tags = 'tags';
  static const String _screenshotTags = 'screenshot_tags';
  static const int maxTagsPerScreenshot = 20;

  final String? databasePathOverride;
  Database? _database;

  Database get _db {
    final Database? db = _database;
    if (db == null) {
      throw StateError('Database is not open');
    }
    return db;
  }

  Future<void> open() async {
    if (_database != null) return;
    final String path =
        databasePathOverride ?? p.join(await getDatabasesPath(), databaseName);
    _database = await openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> _onCreate(Database db, int version) async {
    final Batch batch = db.batch();
    batch.execute('''
      CREATE TABLE $_categories (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        name_key TEXT NOT NULL,
        is_builtin INTEGER NOT NULL DEFAULT 1
          CHECK (is_builtin IN (0, 1)),
        sort_order INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE $_folders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        parent_id INTEGER REFERENCES $_folders(id) ON DELETE SET NULL,
        name TEXT NOT NULL,
        name_key TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE $_screenshots (
        id INTEGER PRIMARY KEY,
        image_path TEXT NOT NULL UNIQUE,
        original_filename TEXT NOT NULL,
        category_id INTEGER NOT NULL DEFAULT 6
          REFERENCES $_categories(id),
        category_source TEXT NOT NULL DEFAULT 'automatic'
          CHECK (category_source IN ('automatic', 'manual')),
        folder_id INTEGER REFERENCES $_folders(id) ON DELETE SET NULL,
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
    batch.execute('''
      CREATE TABLE $_tags (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        name_key TEXT NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE $_screenshotTags (
        screenshot_id INTEGER NOT NULL
          REFERENCES $_screenshots(id) ON DELETE CASCADE,
        tag_id INTEGER NOT NULL
          REFERENCES $_tags(id) ON DELETE CASCADE,
        PRIMARY KEY (screenshot_id, tag_id)
      )
    ''');
    batch.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tags_name_key '
      'ON $_tags(name_key)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_screenshot_tags_tag '
      'ON $_screenshotTags(tag_id)',
    );
    batch.execute('''
      CREATE TABLE $_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE $_recentSearches (
        id INTEGER PRIMARY KEY,
        query_key TEXT NOT NULL UNIQUE,
        display_query TEXT NOT NULL,
        last_used_at INTEGER NOT NULL
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_recent_searches_last_used '
      'ON $_recentSearches(last_used_at DESC)',
    );
    batch.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_name_key '
      'ON $_categories(name_key)',
    );
    batch.execute(
      'CREATE INDEX idx_screenshots_category_id ON $_screenshots(category_id)',
    );
    batch.execute(
      'CREATE INDEX idx_screenshots_folder_id ON $_screenshots(folder_id)',
    );
    batch.execute(
      'CREATE UNIQUE INDEX idx_folders_sibling_name_key '
      'ON $_folders(COALESCE(parent_id, 0), name_key)',
    );
    batch.execute(
      'CREATE INDEX idx_folders_parent_id ON $_folders(parent_id)',
    );
    batch.execute(
      'CREATE INDEX idx_screenshots_imported_at ON $_screenshots(imported_at)',
    );
    batch.execute(
      'CREATE INDEX idx_screenshots_ocr_status ON $_screenshots(ocr_status)',
    );
    batch.execute(
      'CREATE INDEX idx_screenshots_content_sha256 '
      'ON $_screenshots(content_sha256)',
    );
    for (final Category category in Category.seeds) {
      batch.insert(_categories, <String, Object?>{
        'id': category.id,
        'name': category.name,
        'name_key': normalizeText(category.name),
        'is_builtin': 1,
        'sort_order': category.sortOrder,
      });
    }
    const Map<String, String> defaultSettings = <String, String>{
      'theme_mode': 'system',
      'onboarding_completed': 'false',
      'library_view_mode': 'grid',
      'library_sort_order': 'newest_first',
      'search_history_enabled': 'false',
    };
    for (final MapEntry<String, String> entry in defaultSettings.entries) {
      batch.insert(_settings, <String, Object?>{
        'key': entry.key,
        'value': entry.value,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Additive, non-destructive migrations. Failures abort the transaction.
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $_screenshots ADD COLUMN display_name TEXT');
      await db.execute(
        "ALTER TABLE $_screenshots ADD COLUMN search_display_name TEXT NOT NULL DEFAULT ''",
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE $_categories ADD COLUMN name_key TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE $_categories ADD COLUMN is_builtin INTEGER NOT NULL '
        'DEFAULT 1 CHECK (is_builtin IN (0, 1))',
      );
      final List<Map<String, Object?>> rows = await db.query(_categories);
      final Map<String, int> seenKeys = <String, int>{};
      for (final Map<String, Object?> row in rows) {
        final int id = row['id'] as int;
        final String key = normalizeText(row['name'] as String);
        if (key.isEmpty || seenKeys.containsKey(key)) {
          throw StateError('Unexpected duplicate category names during migration');
        }
        seenKeys[key] = id;
        await db.update(
          _categories,
          <String, Object?>{'name_key': key},
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
      }
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_name_key '
        'ON $_categories(name_key)',
      );
      final Map<int, Category> existing = <int, Category>{
        for (final Map<String, Object?> row in rows)
          row['id'] as int: Category(
            id: row['id'] as int,
            name: row['name'] as String,
            sortOrder: row['sort_order'] as int,
          ),
      };
      for (final Category seed in Category.seeds) {
        if (seed.id <= Category.othersId) continue;
        final String key = normalizeText(seed.name);
        final Category? atId = existing[seed.id];
        if (atId != null) {
          if (atId.name != seed.name) {
            throw StateError('Unexpected category at reserved id ${seed.id}');
          }
          continue;
        }
        final int? keyOwner = seenKeys[key];
        if (keyOwner != null && keyOwner != seed.id) {
          throw StateError('Category name collision during migration: ${seed.name}');
        }
        await db.insert(_categories, <String, Object?>{
          'id': seed.id,
          'name': seed.name,
          'name_key': key,
          'is_builtin': 1,
          'sort_order': seed.sortOrder,
        });
      }
    }
    if (oldVersion < 4) {
      await db.execute(
        'ALTER TABLE $_screenshots ADD COLUMN is_favorite INTEGER NOT NULL '
        'DEFAULT 0 CHECK (is_favorite IN (0, 1))',
      );
    }
    if (oldVersion < 5) {
      await db.execute(
        "ALTER TABLE $_screenshots ADD COLUMN personal_note TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE $_screenshots ADD COLUMN search_note TEXT NOT NULL DEFAULT ''",
      );
    }
    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE $_tags (
          id INTEGER PRIMARY KEY,
          name TEXT NOT NULL,
          name_key TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE $_screenshotTags (
          screenshot_id INTEGER NOT NULL
            REFERENCES $_screenshots(id) ON DELETE CASCADE,
          tag_id INTEGER NOT NULL
            REFERENCES $_tags(id) ON DELETE CASCADE,
          PRIMARY KEY (screenshot_id, tag_id)
        )
      ''');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_tags_name_key '
        'ON $_tags(name_key)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_screenshot_tags_tag '
        'ON $_screenshotTags(tag_id)',
      );
    }
    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE $_screenshots ADD COLUMN content_sha256 TEXT',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_screenshots_content_sha256 '
        'ON $_screenshots(content_sha256)',
      );
    }
    if (oldVersion < 8) {
      await db.execute('''
        CREATE TABLE $_recentSearches (
          id INTEGER PRIMARY KEY,
          query_key TEXT NOT NULL UNIQUE,
          display_query TEXT NOT NULL,
          last_used_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_recent_searches_last_used '
        'ON $_recentSearches(last_used_at DESC)',
      );
      await db.insert(
        _settings,
        <String, Object?>{
          'key': 'search_history_enabled',
          'value': 'false',
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    if (oldVersion < 9) {
      // Remove four built-in categories by their stable built-in IDs. Their
      // screenshots move to Others and become manual so later OCR retries
      // never reclassify them. Retained category IDs, custom categories and
      // every screenshot field are preserved.
      await _migrateSimplifyCategories(db);
    }
    if (oldVersion < 10) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $_folders (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          parent_id INTEGER REFERENCES $_folders(id) ON DELETE SET NULL,
          name TEXT NOT NULL,
          name_key TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_folders_sibling_name_key '
        'ON $_folders(COALESCE(parent_id, 0), name_key)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_folders_parent_id '
        'ON $_folders(parent_id)',
      );
      await db.execute(
        'ALTER TABLE $_screenshots ADD COLUMN folder_id INTEGER '
        'REFERENCES $_folders(id) ON DELETE SET NULL',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_screenshots_folder_id '
        'ON $_screenshots(folder_id)',
      );
    }
    if (oldVersion < 11) {
      await _migrateRetireCustomCategories(db);
    }
  }

  /// Schema v11 migration: retires custom categories. Screenshots in custom
  /// categories move to Others with a manual source; the former category name
  /// stays as searchable legacy metadata. Used custom categories get a folder
  /// under "Migrated categories" for screenshots that are still Unfiled;
  /// existing folder assignments and existing folders are never overwritten.
  Future<void> _migrateRetireCustomCategories(Database db) async {
    await db.execute(
      "ALTER TABLE $_screenshots ADD COLUMN legacy_category TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      "ALTER TABLE $_screenshots ADD COLUMN search_legacy_category TEXT NOT NULL DEFAULT ''",
    );
    const Set<int> retainedIds = <int>{
      Category.chatsId,
      Category.receiptsId,
      Category.workStudyId,
      Category.notesId,
      Category.othersId,
      Category.gamingId,
      Category.shoppingId,
      Category.socialMediaId,
    };
    final List<Map<String, Object?>> rows = await db.query(
      _categories,
      columns: <String>['id', 'name'],
      orderBy: 'sort_order ASC, id ASC',
    );
    final int ms = DateTime.now().toUtc().millisecondsSinceEpoch;
    int? migratedRootId;
    Future<int> ensureFolder(String name, int? parentId) async {
      final String key = folderNameKeyFor(name);
      final List<Map<String, Object?>> existing = await db.query(
        _folders,
        columns: <String>['id'],
        where: 'COALESCE(parent_id, 0) = ? AND name_key = ?',
        whereArgs: <Object?>[parentId ?? 0, key],
        limit: 1,
      );
      if (existing.isNotEmpty) return existing.first['id'] as int;
      return db.insert(_folders, <String, Object?>{
        'parent_id': parentId,
        'name': name,
        'name_key': key,
        'created_at': ms,
        'updated_at': ms,
      });
    }

    for (final Map<String, Object?> row in rows) {
      final int id = row['id'] as int;
      if (retainedIds.contains(id)) continue;
      final String rawName = ((row['name'] as String?) ?? '').trim();
      final List<Map<String, Object?>> countRows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM $_screenshots WHERE category_id = ?',
        <Object?>[id],
      );
      final int count = (countRows.first['c'] as num?)?.toInt() ?? 0;
      if (count > 0) {
        final String folderName = _migratedFolderName(rawName, id);
        migratedRootId ??= await ensureFolder('Migrated categories', null);
        final int folderId = await ensureFolder(folderName, migratedRootId);
        await db.rawUpdate(
          'UPDATE $_screenshots SET category_id = ?, category_source = ?, '
          'legacy_category = ?, search_legacy_category = ?, updated_at = ?, '
          'folder_id = COALESCE(folder_id, ?) WHERE category_id = ?',
          <Object?>[
            Category.othersId,
            CategorySource.manual.dbValue,
            rawName,
            normalizeText(rawName),
            ms,
            folderId,
            id,
          ],
        );
      }
    }
    final String placeholders = retainedIds.map((_) => '?').join(',');
    await db.delete(
      _categories,
      where: 'id NOT IN ($placeholders)',
      whereArgs: retainedIds.toList(),
    );
    for (final Category seed in Category.seeds) {
      await db.update(
        _categories,
        <String, Object?>{'sort_order': seed.sortOrder},
        where: 'id = ?',
        whereArgs: <Object?>[seed.id],
      );
    }
  }

  static String _migratedFolderName(String raw, int categoryId) {
    final String cleaned = raw
        .replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String name = cleaned.isEmpty ? 'Category $categoryId' : cleaned;
    final List<int> runes = name.runes.toList();
    if (runes.length > folderNameMaxLength) {
      name = String.fromCharCodes(runes.take(folderNameMaxLength)).trim();
    }
    return name.isEmpty ? 'Category $categoryId' : name;
  }

  /// Schema v9 migration: moves screenshots from the removed built-in IDs to
  /// Others, removes only those built-in rows and renumbers retained built-in
  /// sort order. Runs inside the onUpgrade transaction.
  Future<void> _migrateSimplifyCategories(Database db) async {
    final List<Map<String, Object?>> others = await db.query(
      _categories,
      columns: <String>['id'],
      where: 'id = ? AND is_builtin = 1',
      whereArgs: <Object?>[Category.othersId],
      limit: 1,
    );
    if (others.isEmpty) {
      throw StateError('Others category is missing during migration');
    }
    final String placeholders = Category.removedBuiltInIds
        .map((_) => '?')
        .join(',');
    final int ms = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.rawUpdate(
      'UPDATE $_screenshots SET category_id = ?, category_source = ?, '
      'updated_at = ? WHERE category_id IN ($placeholders)',
      <Object?>[
        Category.othersId,
        CategorySource.manual.dbValue,
        ms,
        ...Category.removedBuiltInIds,
      ],
    );
    await db.delete(
      _categories,
      where: 'id IN ($placeholders) AND is_builtin = 1',
      whereArgs: <Object?>[...Category.removedBuiltInIds],
    );
    for (final Category seed in Category.seeds) {
      await db.update(
        _categories,
        <String, Object?>{'sort_order': seed.sortOrder},
        where: 'id = ? AND is_builtin = 1',
        whereArgs: <Object?>[seed.id],
      );
    }
  }

  // ---------------------------------------------------------------------------
  // SettingsRepository
  // ---------------------------------------------------------------------------

  @override
  Future<String?> getValue(String key) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _settings,
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  @override
  Future<void> setValue(String key, String value) async {
    await _db.insert(
      _settings,
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // SearchHistoryRepository
  // ---------------------------------------------------------------------------

  @override
  Future<List<RecentSearch>> recentSearches({int limit = 20}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _recentSearches,
      orderBy: 'last_used_at DESC, id DESC',
      limit: limit,
    );
    return rows
        .map(
          (r) => RecentSearch(
            id: r['id'] as int,
            queryKey: r['query_key'] as String,
            displayQuery: r['display_query'] as String,
            lastUsedAt: DateTime.fromMillisecondsSinceEpoch(
              r['last_used_at'] as int,
              isUtc: true,
            ),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> recordSearch({
    required String displayQuery,
    required String queryKey,
    required DateTime usedAt,
    int maxEntries = 20,
  }) async {
    if (queryKey.isEmpty) return;
    await _db.transaction<void>((txn) async {
      await txn.delete(
        _recentSearches,
        where: 'query_key = ?',
        whereArgs: <Object?>[queryKey],
      );
      await txn.insert(_recentSearches, <String, Object?>{
        'query_key': queryKey,
        'display_query': displayQuery,
        'last_used_at': usedAt.toUtc().millisecondsSinceEpoch,
      });
      await txn.rawDelete(
        'DELETE FROM $_recentSearches WHERE id NOT IN '
        '(SELECT id FROM $_recentSearches '
        'ORDER BY last_used_at DESC, id DESC LIMIT ?)',
        <Object?>[maxEntries],
      );
    });
  }

  @override
  Future<void> removeRecentSearch(int id) async {
    await _db.delete(
      _recentSearches,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  @override
  Future<void> clearRecentSearches() async {
    await _db.delete(_recentSearches);
  }

  // ---------------------------------------------------------------------------
  // Mapping
  // ---------------------------------------------------------------------------

  Screenshot _mapRow(Map<String, Object?> row) {
    return Screenshot(
      id: row['id'] as int,
      imagePath: row['image_path'] as String,
      originalFilename: row['original_filename'] as String,
      categoryId: row['category_id'] as int,
      categorySource: CategorySource.fromDb(row['category_source'] as String),
      folderId: row['folder_id'] as int?,
      ocrText: (row['ocr_text'] as String?) ?? '',
      searchText: (row['search_text'] as String?) ?? '',
      ocrStatus: OcrStatus.fromDb(row['ocr_status'] as String),
      ocrErrorCode: row['ocr_error_code'] as String?,
      ocrAttempts: row['ocr_attempts'] as int,
      importedAt: DateTime.fromMillisecondsSinceEpoch(
        row['imported_at'] as int,
        isUtc: true,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row['updated_at'] as int,
        isUtc: true,
      ),
      fileSizeBytes: row['file_size_bytes'] as int,
      lifecycleStatus: LifecycleStatus.fromDb(row['lifecycle_status'] as String),
      searchFilename: (row['search_filename'] as String?) ?? '',
      displayName: row['display_name'] as String?,
      searchDisplayName: (row['search_display_name'] as String?) ?? '',
      isFavorite: ((row['is_favorite'] as int?) ?? 0) == 1,
      personalNote: (row['personal_note'] as String?) ?? '',
      searchNote: (row['search_note'] as String?) ?? '',
      categoryLabel: row['category_name'] as String?,
      matchedTagName: row['matched_tag'] as String?,
      contentSha256: row['content_sha256'] as String?,
      legacyCategory: (row['legacy_category'] as String?) ?? '',
      searchLegacyCategory: (row['search_legacy_category'] as String?) ?? '',
    );
  }

  static const String _categoryNameExpr =
      '(SELECT name FROM $_categories WHERE $_categories.id = '
      '$_screenshots.category_id)';

  static const String _summaryColumns =
      'id, image_path, original_filename, category_id, category_source, '
      'folder_id, '
      "'' AS ocr_text, '' AS search_text, search_filename, "
      'display_name, search_display_name, is_favorite, ocr_status, '
      'ocr_error_code, ocr_attempts, imported_at, updated_at, '
      'file_size_bytes, lifecycle_status, '
      '$_categoryNameExpr AS category_name';

  // ---------------------------------------------------------------------------
  // Categories
  // ---------------------------------------------------------------------------

  @override
  Future<List<Category>> categories() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _categories,
      orderBy:
          'CASE WHEN id = ${Category.othersId} THEN 1 ELSE 0 END, '
          'sort_order ASC, id ASC',
    );
    return rows
        .map(
          (r) => Category(
            id: r['id'] as int,
            name: r['name'] as String,
            sortOrder: r['sort_order'] as int,
            isBuiltIn: (r['is_builtin'] as int? ?? 1) == 1,
          ),
        )
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Virtual folders
  // ---------------------------------------------------------------------------

  Folder _mapFolder(Map<String, Object?> row) => Folder(
    id: row['id'] as int,
    parentId: row['parent_id'] as int?,
    name: row['name'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row['created_at'] as int,
      isUtc: true,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row['updated_at'] as int,
      isUtc: true,
    ),
  );

  String _validatedFolderNameKey(String name) {
    final String trimmed = name.trim();
    if (validateFolderName(trimmed) != null) {
      throw StateError('Invalid folder name');
    }
    return folderNameKeyFor(trimmed);
  }

  Future<int> _folderDepthFromParent(
    DatabaseExecutor txn,
    int? parentId,
  ) async {
    int depth = 0;
    final Set<int> seen = <int>{};
    int? current = parentId;
    while (current != null) {
      if (!seen.add(current)) {
        throw StateError('Invalid folder hierarchy');
      }
      final List<Map<String, Object?>> rows = await txn.query(
        _folders,
        columns: <String>['id', 'parent_id'],
        where: 'id = ?',
        whereArgs: <Object?>[current],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Unknown parent folder');
      depth++;
      current = rows.first['parent_id'] as int?;
    }
    return depth;
  }

  Future<int> _folderSubtreeHeight(
    DatabaseExecutor txn,
    int folderId,
    Set<int> path,
  ) async {
    if (!path.add(folderId)) throw StateError('Invalid folder hierarchy');
    final List<Map<String, Object?>> children = await txn.query(
      _folders,
      columns: <String>['id'],
      where: 'parent_id = ?',
      whereArgs: <Object?>[folderId],
    );
    int childHeight = 0;
    for (final Map<String, Object?> child in children) {
      final int height = await _folderSubtreeHeight(
        txn,
        child['id'] as int,
        path,
      );
      if (height > childHeight) childHeight = height;
    }
    path.remove(folderId);
    return 1 + childHeight;
  }

  Future<Map<String, Object?>?> _folderRow(
    DatabaseExecutor txn,
    int id,
  ) async {
    final List<Map<String, Object?>> rows = await txn.query(
      _folders,
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<String>> _folderSiblingNames(
    DatabaseExecutor txn,
    int? parentId,
    String key, {
    int? excludeId,
  }) async {
    final List<Map<String, Object?>> rows = await txn.query(
      _folders,
      columns: <String>['name'],
      where:
          'name_key = ? AND COALESCE(parent_id, 0) = ?'
          '${excludeId == null ? '' : ' AND id != ?'}',
      whereArgs: <Object?>[key, parentId ?? 0, ?excludeId],
      orderBy: 'name_key ASC, id ASC',
    );
    return rows.map((r) => r['name'] as String).toList(growable: false);
  }

  Future<bool> _folderWouldCycle(
    DatabaseExecutor txn,
    int folderId,
    int? newParentId,
  ) async {
    int? current = newParentId;
    final Set<int> seen = <int>{};
    while (current != null) {
      if (current == folderId) return true;
      if (!seen.add(current)) throw StateError('Invalid folder hierarchy');
      final List<Map<String, Object?>> rows = await txn.query(
        _folders,
        columns: <String>['parent_id'],
        where: 'id = ?',
        whereArgs: <Object?>[current],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Unknown parent folder');
      current = rows.first['parent_id'] as int?;
    }
    return false;
  }

  @override
  Future<List<Folder>> allFolders() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _folders,
      orderBy: 'name_key ASC, id ASC',
    );
    return rows.map(_mapFolder).toList(growable: false);
  }

  @override
  Future<List<Folder>> childFolders(int? parentId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _folders,
      where: parentId == null ? 'parent_id IS NULL' : 'parent_id = ?',
      whereArgs: parentId == null ? null : <Object?>[parentId],
      orderBy: 'name_key ASC, id ASC',
    );
    return rows.map(_mapFolder).toList(growable: false);
  }

  @override
  Future<List<Folder>> folderPath(int folderId) async {
    final List<Folder> path = <Folder>[];
    final Set<int> seen = <int>{};
    int? current = folderId;
    while (current != null) {
      if (!seen.add(current)) throw StateError('Invalid folder hierarchy');
      final List<Map<String, Object?>> rows = await _db.query(
        _folders,
        where: 'id = ?',
        whereArgs: <Object?>[current],
        limit: 1,
      );
      if (rows.isEmpty) break;
      final Folder folder = _mapFolder(rows.first);
      path.insert(0, folder);
      current = folder.parentId;
    }
    return path;
  }

  @override
  Future<Folder> createFolder({
    required String name,
    int? parentId,
    DateTime? now,
  }) async {
    final String trimmed = name.trim();
    final String key = _validatedFolderNameKey(trimmed);
    final Folder created = await _db.transaction<Folder>((txn) async {
      final int parentDepth = await _folderDepthFromParent(txn, parentId);
      if (parentDepth + 1 > maxFolderDepth) {
        throw StateError('Maximum folder depth reached');
      }
      final List<String> clash = await _folderSiblingNames(txn, parentId, key);
      if (clash.isNotEmpty) throw StateError('Duplicate folder name');
      final int ms = (now ?? DateTime.now().toUtc())
          .toUtc()
          .millisecondsSinceEpoch;
      final int id = await txn.insert(_folders, <String, Object?>{
        'parent_id': parentId,
        'name': trimmed,
        'name_key': key,
        'created_at': ms,
        'updated_at': ms,
      });
      return Folder(
        id: id,
        parentId: parentId,
        name: trimmed,
        createdAt: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      );
    });
    notifyListeners();
    return created;
  }

  @override
  Future<void> renameFolder(int id, String name, {DateTime? now}) async {
    final String trimmed = name.trim();
    final String key = _validatedFolderNameKey(trimmed);
    await _db.transaction<void>((txn) async {
      final Map<String, Object?>? row = await _folderRow(txn, id);
      if (row == null) throw StateError('Unknown folder');
      final int? parentId = row['parent_id'] as int?;
      final List<String> clash = await _folderSiblingNames(
        txn,
        parentId,
        key,
        excludeId: id,
      );
      if (clash.isNotEmpty) throw StateError('Duplicate folder name');
      await txn.update(
        _folders,
        <String, Object?>{
          'name': trimmed,
          'name_key': key,
          'updated_at': (now ?? DateTime.now().toUtc())
              .toUtc()
              .millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
    notifyListeners();
  }

  @override
  Future<void> moveFolder(int id, int? newParentId, {DateTime? now}) async {
    await _db.transaction<void>((txn) async {
      final Map<String, Object?>? row = await _folderRow(txn, id);
      if (row == null) throw StateError('Unknown folder');
      final int? currentParent = row['parent_id'] as int?;
      if (currentParent == newParentId) return;
      if (await _folderWouldCycle(txn, id, newParentId)) {
        throw StateError('Cannot move a folder into itself or its descendant');
      }
      final int parentDepth = await _folderDepthFromParent(txn, newParentId);
      final int height = await _folderSubtreeHeight(txn, id, <int>{});
      if (parentDepth + height > maxFolderDepth) {
        throw StateError('Maximum folder depth reached');
      }
      final List<String> conflicts = await _folderSiblingNames(
        txn,
        newParentId,
        row['name_key'] as String,
        excludeId: id,
      );
      if (conflicts.isNotEmpty) throw FolderConflictException(conflicts);
      await txn.update(
        _folders,
        <String, Object?>{
          'parent_id': newParentId,
          'updated_at': (now ?? DateTime.now().toUtc())
              .toUtc()
              .millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
    notifyListeners();
  }

  @override
  Future<List<String>> folderMoveConflicts(int id, int? newParentId) async {
    return _db.transaction<List<String>>((txn) async {
      final Map<String, Object?>? row = await _folderRow(txn, id);
      if (row == null) throw StateError('Unknown folder');
      if ((row['parent_id'] as int?) == newParentId) {
        return const <String>[];
      }
      if (await _folderWouldCycle(txn, id, newParentId)) {
        throw StateError('Cannot move a folder into itself or its descendant');
      }
      await _folderDepthFromParent(txn, newParentId);
      return _folderSiblingNames(
        txn,
        newParentId,
        row['name_key'] as String,
        excludeId: id,
      );
    });
  }

  Future<List<String>> _deleteConflicts(
    DatabaseExecutor txn,
    Map<String, Object?> folder,
  ) async {
    final int id = folder['id'] as int;
    final int? destination = folder['parent_id'] as int?;
    final List<Map<String, Object?>> children = await txn.query(
      _folders,
      columns: <String>['name', 'name_key'],
      where: 'parent_id = ?',
      whereArgs: <Object?>[id],
      orderBy: 'name_key ASC, id ASC',
    );
    final List<String> conflicts = <String>[];
    for (final Map<String, Object?> child in children) {
      final List<Map<String, Object?>> rows = await txn.query(
        _folders,
        columns: <String>['id'],
        where:
            'name_key = ? AND COALESCE(parent_id, 0) = ? AND id != ?',
        whereArgs: <Object?>[child['name_key'], destination ?? 0, id],
        limit: 1,
      );
      if (rows.isNotEmpty) conflicts.add(child['name'] as String);
    }
    return conflicts;
  }

  @override
  Future<List<String>> folderDeleteConflicts(int id) async {
    return _db.transaction<List<String>>((txn) async {
      final Map<String, Object?>? row = await _folderRow(txn, id);
      if (row == null) throw StateError('Unknown folder');
      return _deleteConflicts(txn, row);
    });
  }

  @override
  Future<FolderDeleteResult> deleteFolder(int id, {DateTime? now}) async {
    final FolderDeleteResult result = await _db.transaction<FolderDeleteResult>(
      (txn) async {
        final Map<String, Object?>? row = await _folderRow(txn, id);
        if (row == null) throw StateError('Unknown folder');
        final int? destination = row['parent_id'] as int?;
        final List<String> conflicts = await _deleteConflicts(txn, row);
        if (conflicts.isNotEmpty) throw FolderConflictException(conflicts);
        final int ms = (now ?? DateTime.now().toUtc())
            .toUtc()
            .millisecondsSinceEpoch;
        final int movedScreenshots = await txn.rawUpdate(
          'UPDATE $_screenshots SET folder_id = ?, updated_at = ? '
          'WHERE folder_id = ?',
          <Object?>[destination, ms, id],
        );
        final int movedSubfolders = await txn.rawUpdate(
          'UPDATE $_folders SET parent_id = ?, updated_at = ? '
          'WHERE parent_id = ?',
          <Object?>[destination, ms, id],
        );
        await txn.delete(_folders, where: 'id = ?', whereArgs: <Object?>[id]);
        return FolderDeleteResult(
          movedScreenshots: movedScreenshots,
          movedSubfolders: movedSubfolders,
          destinationParentId: destination,
        );
      },
    );
    notifyListeners();
    return result;
  }

  @override
  Future<void> moveScreenshotToFolder(
    int screenshotId,
    int? folderId, {
    DateTime? updatedAt,
  }) async {
    await _db.transaction<void>((txn) async {
      if (folderId != null) {
        final Map<String, Object?>? folder = await _folderRow(txn, folderId);
        if (folder == null) throw StateError('Unknown folder');
      }
      final int updated = await txn.update(
        _screenshots,
        <String, Object?>{
          'folder_id': folderId,
          'updated_at': (updatedAt ?? DateTime.now().toUtc())
              .toUtc()
              .millisecondsSinceEpoch,
        },
        where: 'id = ? AND lifecycle_status = ?',
        whereArgs: <Object?>[screenshotId, LifecycleStatus.ready.dbValue],
      );
      if (updated == 0) throw StateError('Screenshot not available');
    });
    notifyListeners();
  }

  @override
  Future<void> removeScreenshotFromFolder(
    int screenshotId, {
    DateTime? updatedAt,
  }) => moveScreenshotToFolder(screenshotId, null, updatedAt: updatedAt);

  @override
  Future<int> moveScreenshotsToFolder(
    List<int> ids,
    int? folderId, {
    DateTime? updatedAt,
  }) async {
    if (ids.isEmpty) return 0;
    final List<int> uniqueIds = ids.toSet().toList(growable: false);
    final String placeholders = List<String>.filled(
      uniqueIds.length,
      '?',
    ).join(',');
    final int ms = (updatedAt ?? DateTime.now().toUtc())
        .toUtc()
        .millisecondsSinceEpoch;
    final int count = await _db.transaction<int>((txn) async {
      if (folderId != null) {
        final Map<String, Object?>? folder = await _folderRow(txn, folderId);
        if (folder == null) throw StateError('Unknown folder');
      }
      return txn.rawUpdate(
        'UPDATE $_screenshots SET folder_id = ?, updated_at = ? '
        'WHERE lifecycle_status = ? AND id IN ($placeholders)',
        <Object?>[
          folderId,
          ms,
          LifecycleStatus.ready.dbValue,
          ...uniqueIds,
        ],
      );
    });
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<FolderCounts> folderCounts(int folderId) async {
    final Map<String, Object?>? folder = await _folderRow(_db, folderId);
    if (folder == null) throw StateError('Unknown folder');
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'WITH RECURSIVE subtree(id) AS ('
      'SELECT ? '
      'UNION ALL '
      'SELECT f.id FROM $_folders f JOIN subtree s ON f.parent_id = s.id'
      ') '
      'SELECT '
      '(SELECT COUNT(*) FROM $_screenshots '
      'WHERE lifecycle_status = ? AND folder_id = ?) AS direct_shots, '
      '(SELECT COUNT(*) FROM $_screenshots '
      'WHERE lifecycle_status = ? AND folder_id IN (SELECT id FROM subtree)) '
      'AS recursive_shots, '
      '(SELECT COUNT(*) FROM $_folders WHERE parent_id = ?) AS direct_folders, '
      '(SELECT COUNT(*) FROM subtree) AS total_nodes',
      <Object?>[
        folderId,
        LifecycleStatus.ready.dbValue,
        folderId,
        LifecycleStatus.ready.dbValue,
        folderId,
      ],
    );
    final Map<String, Object?> r = rows.first;
    final int totalNodes = (r['total_nodes'] as num?)?.toInt() ?? 0;
    return FolderCounts(
      folderId: folderId,
      directScreenshots: (r['direct_shots'] as num?)?.toInt() ?? 0,
      recursiveScreenshots: (r['recursive_shots'] as num?)?.toInt() ?? 0,
      directSubfolders: (r['direct_folders'] as num?)?.toInt() ?? 0,
      recursiveSubfolders: totalNodes > 0 ? totalNodes - 1 : 0,
    );
  }

  @override
  Future<List<int>> folderSubtreeIds(int folderId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'WITH RECURSIVE subtree(id) AS ('
      'SELECT ? '
      'UNION ALL '
      'SELECT f.id FROM $_folders f JOIN subtree s ON f.parent_id = s.id'
      ') SELECT id FROM subtree ORDER BY id ASC',
      <Object?>[folderId],
    );
    return rows
        .map((r) => r['id'] as int)
        .toList(growable: false);
  }

  @override
  Future<int> unfiledCount() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM $_screenshots '
      'WHERE lifecycle_status = ? AND folder_id IS NULL',
      <Object?>[LifecycleStatus.ready.dbValue],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  // ---------------------------------------------------------------------------
  // Tags
  // ---------------------------------------------------------------------------

  static Tag _mapTag(Map<String, Object?> row) =>
      Tag(id: row['id'] as int, name: row['name'] as String);

  @override
  Future<List<Tag>> tags() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _tags,
      orderBy: 'name_key ASC, id ASC',
    );
    return rows.map(_mapTag).toList(growable: false);
  }

  @override
  Future<List<Tag>> tagsForScreenshot(int screenshotId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT t.id, t.name FROM $_tags t '
      'JOIN $_screenshotTags st ON st.tag_id = t.id '
      'WHERE st.screenshot_id = ? ORDER BY t.name_key ASC, t.id ASC',
      <Object?>[screenshotId],
    );
    return rows.map(_mapTag).toList(growable: false);
  }

  String _validatedTagKey(String name) {
    final String trimmed = name.trim();
    if (validateTagName(trimmed) != null) {
      throw StateError('Invalid tag name');
    }
    return nameKeyFor(trimmed);
  }

  @override
  Future<Tag> createTag(String name) async {
    final String trimmed = name.trim();
    final String key = _validatedTagKey(trimmed);
    final Tag created = await _db.transaction<Tag>((txn) async {
      final List<Map<String, Object?>> clash = await txn.query(
        _tags,
        columns: <String>['id'],
        where: 'name_key = ?',
        whereArgs: <Object?>[key],
        limit: 1,
      );
      if (clash.isNotEmpty) throw StateError('Duplicate tag name');
      final List<Map<String, Object?>> maxRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(id), 0) AS max_id FROM $_tags',
      );
      final int id = ((maxRows.first['max_id'] as int?) ?? 0) + 1;
      await txn.insert(_tags, <String, Object?>{
        'id': id,
        'name': trimmed,
        'name_key': key,
      });
      return Tag(id: id, name: trimmed);
    });
    notifyListeners();
    return created;
  }

  @override
  Future<void> renameTag(int id, String name) async {
    final String trimmed = name.trim();
    final String key = _validatedTagKey(trimmed);
    await _db.transaction<void>((txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        _tags,
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Unknown tag');
      final List<Map<String, Object?>> clash = await txn.query(
        _tags,
        columns: <String>['id'],
        where: 'name_key = ? AND id != ?',
        whereArgs: <Object?>[key, id],
        limit: 1,
      );
      if (clash.isNotEmpty) throw StateError('Duplicate tag name');
      await txn.update(
        _tags,
        <String, Object?>{'name': trimmed, 'name_key': key},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
    notifyListeners();
  }

  @override
  Future<int> deleteTag(int id) async {
    final int affected = await _db.transaction<int>((txn) async {
      final List<Map<String, Object?>> rows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM $_screenshotTags WHERE tag_id = ?',
        <Object?>[id],
      );
      final int count = (rows.first['c'] as int?) ?? 0;
      await txn.delete(_tags, where: 'id = ?', whereArgs: <Object?>[id]);
      return count;
    });
    notifyListeners();
    return affected;
  }

  @override
  Future<void> attachTag(int screenshotId, int tagId) async {
    await _db.transaction<void>((txn) async {
      final List<Map<String, Object?>> shot = await txn.query(
        _screenshots,
        columns: <String>['id'],
        where: 'id = ? AND lifecycle_status = ?',
        whereArgs: <Object?>[screenshotId, LifecycleStatus.ready.dbValue],
        limit: 1,
      );
      if (shot.isEmpty) throw StateError('Screenshot not available');
      final List<Map<String, Object?>> existing = await txn.query(
        _screenshotTags,
        columns: <String>['tag_id'],
        where: 'screenshot_id = ? AND tag_id = ?',
        whereArgs: <Object?>[screenshotId, tagId],
        limit: 1,
      );
      if (existing.isNotEmpty) return;
      final List<Map<String, Object?>> countRows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM $_screenshotTags WHERE screenshot_id = ?',
        <Object?>[screenshotId],
      );
      if (((countRows.first['c'] as int?) ?? 0) >= maxTagsPerScreenshot) {
        throw StateError('Tag limit reached');
      }
      await txn.insert(_screenshotTags, <String, Object?>{
        'screenshot_id': screenshotId,
        'tag_id': tagId,
      });
    });
    notifyListeners();
  }

  @override
  Future<void> detachTag(int screenshotId, int tagId) async {
    await _db.delete(
      _screenshotTags,
      where: 'screenshot_id = ? AND tag_id = ?',
      whereArgs: <Object?>[screenshotId, tagId],
    );
    notifyListeners();
  }

  @override
  Future<List<TagCount>> tagCounts() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT t.id, t.name, COUNT(st.screenshot_id) AS c FROM $_tags t '
      'LEFT JOIN $_screenshotTags st ON st.tag_id = t.id '
      'GROUP BY t.id, t.name ORDER BY t.name_key ASC, t.id ASC',
    );
    return rows
        .map(
          (r) => TagCount(
            tag: Tag(id: r['id'] as int, name: r['name'] as String),
            count: (r['c'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Import lifecycle
  // ---------------------------------------------------------------------------

  @override
  Future<int> createImporting({
    required String imagePath,
    required String originalFilename,
    required DateTime importedAt,
    int? folderId,
  }) async {
    final int ms = importedAt.toUtc().millisecondsSinceEpoch;
    final int id = await _db.transaction<int>((txn) async {
      if (folderId != null) {
        final Map<String, Object?>? folder = await _folderRow(txn, folderId);
        if (folder == null) throw StateError('Unknown folder');
      }
      return txn.insert(_screenshots, <String, Object?>{
        'image_path': imagePath,
        'folder_id': folderId,
        'original_filename': originalFilename,
        'category_id': Category.othersId,
        'category_source': CategorySource.automatic.dbValue,
        'ocr_text': '',
        'search_text': '',
        'search_filename': normalizeFilename(originalFilename),
        'display_name': null,
        'search_display_name': '',
        'is_favorite': 0,
        'personal_note': '',
        'search_note': '',
        'ocr_status': OcrStatus.pending.dbValue,
        'ocr_error_code': null,
        'ocr_attempts': 0,
        'imported_at': ms,
        'updated_at': ms,
        'file_size_bytes': 0,
        'lifecycle_status': LifecycleStatus.importing.dbValue,
      });
    });
    notifyListeners();
    return id;
  }

  @override
  Future<void> markReady(
    int id,
    int fileSizeBytes,
    DateTime updatedAt, {
    String? contentSha256,
  }) async {
    await _db.update(
      _screenshots,
      <String, Object?>{
        'lifecycle_status': LifecycleStatus.ready.dbValue,
        'ocr_status': OcrStatus.pending.dbValue,
        'file_size_bytes': fileSizeBytes,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
        'content_sha256': ?contentSha256,
      },
      where: 'id = ? AND lifecycle_status = ?',
      whereArgs: <Object?>[id, LifecycleStatus.importing.dbValue],
    );
    notifyListeners();
  }

  @override
  Future<void> setContentSha256(int id, String sha256) async {
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{'content_sha256': sha256},
      where: 'id = ? AND lifecycle_status = ? AND content_sha256 IS NULL',
      whereArgs: <Object?>[id, LifecycleStatus.ready.dbValue],
    );
    if (count > 0) notifyListeners();
  }

  @override
  Future<List<Screenshot>> screenshotsMissingHash({required int limit}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      where: 'lifecycle_status = ? AND content_sha256 IS NULL',
      whereArgs: <Object?>[LifecycleStatus.ready.dbValue],
      orderBy: 'id ASC',
      limit: limit,
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Future<List<Screenshot>> readyBySize(int sizeBytes) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      where: 'lifecycle_status = ? AND file_size_bytes = ?',
      whereArgs: <Object?>[LifecycleStatus.ready.dbValue, sizeBytes],
      orderBy: 'id ASC',
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Future<void> removeIncomplete(int id) async {
    await _db.delete(
      _screenshots,
      where: 'id = ? AND lifecycle_status = ?',
      whereArgs: <Object?>[id, LifecycleStatus.importing.dbValue],
    );
    notifyListeners();
  }

  @override
  Future<List<Screenshot>> importingScreenshots() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      where: 'lifecycle_status = ?',
      whereArgs: <Object?>[LifecycleStatus.importing.dbValue],
      orderBy: 'id ASC',
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Future<List<Screenshot>> deletingScreenshots() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      where: 'lifecycle_status = ?',
      whereArgs: <Object?>[LifecycleStatus.deleting.dbValue],
      orderBy: 'id ASC',
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Queries
  // ---------------------------------------------------------------------------

  @override
  Future<Screenshot?> getById(int id) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT s.*, '
      '(SELECT name FROM $_categories WHERE $_categories.id = '
      's.category_id) AS category_name '
      'FROM $_screenshots s WHERE s.id = ? LIMIT 1',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return _mapRow(rows.first);
  }

  String _orderBy(LibrarySortOrder sort) => sort == LibrarySortOrder.newestFirst
      ? 'imported_at DESC, id DESC'
      : 'imported_at ASC, id ASC';

  static void _checkFolderScope(bool unfiledOnly, int? folderId) {
    if (unfiledOnly && folderId != null) {
      throw ArgumentError('Cannot combine unfiledOnly and folderId');
    }
  }

  static String _folderWhereClause({
    required String prefix,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required List<Object?> args,
  }) {
    if (unfiledOnly) return ' AND ${prefix}folder_id IS NULL';
    if (folderId == null) return '';
    args.add(folderId);
    if (!includeDescendantFolders) return ' AND ${prefix}folder_id = ?';
    return ' AND ${prefix}folder_id IN ('
        'WITH RECURSIVE subtree(id) AS ('
        'SELECT ? '
        'UNION ALL '
        'SELECT f.id FROM $_folders f JOIN subtree s ON f.parent_id = s.id'
        ') SELECT id FROM subtree)';
  }

  @override
  Future<List<Screenshot>> readyScreenshots({
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  }) async {
    _checkFolderScope(unfiledOnly, folderId);
    final List<Object?> folderArgs = <Object?>[];
    final String folderClause = _folderWhereClause(
      prefix: '',
      folderId: folderId,
      unfiledOnly: unfiledOnly,
      includeDescendantFolders: includeDescendantFolders,
      args: folderArgs,
    );
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      columns: _summaryColumns.split(',').map((s) => s.trim()).toList(),
      where:
          'lifecycle_status = ?'
          '${categoryId == null ? '' : ' AND category_id = ?'}'
          '${favoritesOnly ? ' AND is_favorite = 1' : ''}'
          '${tagId == null ? '' : ' AND EXISTS (SELECT 1 FROM $_screenshotTags st WHERE st.screenshot_id = $_screenshots.id AND st.tag_id = ?)'}'
          '${importedFromMs == null ? '' : ' AND imported_at >= ?'}'
          '${importedToMs == null ? '' : ' AND imported_at < ?'}'
          '$folderClause',
      whereArgs: <Object?>[
        LifecycleStatus.ready.dbValue,
        ?categoryId,
        ?tagId,
        ?importedFromMs,
        ?importedToMs,
        ...folderArgs,
      ],
      orderBy: _orderBy(sort),
      limit: limit,
      offset: offset,
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Future<int> countReady({
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
  }) async {
    _checkFolderScope(unfiledOnly, folderId);
    final List<Object?> folderArgs = <Object?>[];
    final String folderClause = _folderWhereClause(
      prefix: '',
      folderId: folderId,
      unfiledOnly: unfiledOnly,
      includeDescendantFolders: includeDescendantFolders,
      args: folderArgs,
    );
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM $_screenshots '
      'WHERE lifecycle_status = ?'
      '${categoryId == null ? '' : ' AND category_id = ?'}'
      '${favoritesOnly ? ' AND is_favorite = 1' : ''}'
      '${tagId == null ? '' : ' AND EXISTS (SELECT 1 FROM $_screenshotTags st WHERE st.screenshot_id = $_screenshots.id AND st.tag_id = ?)'}'
      '${importedFromMs == null ? '' : ' AND imported_at >= ?'}'
      '${importedToMs == null ? '' : ' AND imported_at < ?'}'
      '$folderClause',
      <Object?>[
        LifecycleStatus.ready.dbValue,
        ?categoryId,
        ?tagId,
        ?importedFromMs,
        ?importedToMs,
        ...folderArgs,
      ],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  @override
  Future<List<Screenshot>> searchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  }) async {
    _checkFolderScope(unfiledOnly, folderId);
    final String categoryClause =
        categoryId == null ? '' : 'AND s.category_id = ? ';
    final String favoriteClause = favoritesOnly ? 'AND s.is_favorite = 1 ' : '';
    final String tagFilterClause = tagId == null
        ? ''
        : 'AND EXISTS (SELECT 1 FROM $_screenshotTags fst '
              'WHERE fst.screenshot_id = s.id AND fst.tag_id = ?) ';
    final String dateFilterClause =
        '${importedFromMs == null ? '' : 'AND s.imported_at >= ? '}'
        '${importedToMs == null ? '' : 'AND s.imported_at < ? '}';
    final List<Object?> folderArgs = <Object?>[];
    final String folderClause = _folderWhereClause(
      prefix: 's.',
      folderId: folderId,
      unfiledOnly: unfiledOnly,
      includeDescendantFolders: includeDescendantFolders,
      args: folderArgs,
    );
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT s.*, '
      '(SELECT name FROM $_categories WHERE $_categories.id = '
      's.category_id) AS category_name, '
      '(SELECT t.name FROM $_tags t '
      'JOIN $_screenshotTags mt ON mt.tag_id = t.id '
      'WHERE mt.screenshot_id = s.id '
      'AND instr(t.name_key, ?) > 0 ORDER BY t.id LIMIT 1) AS matched_tag '
      'FROM $_screenshots s '
      'WHERE s.lifecycle_status = ? '
      '$categoryClause'
      '$favoriteClause'
      '$tagFilterClause'
      '$dateFilterClause'
      '$folderClause'
      'AND (instr(s.search_text, ?) > 0 OR instr(s.search_filename, ?) > 0 '
      'OR instr(s.search_display_name, ?) > 0 '
      'OR instr(s.search_note, ?) > 0 '
      'OR instr(s.search_legacy_category, ?) > 0 '
      'OR EXISTS (SELECT 1 FROM $_screenshotTags st '
      'JOIN $_tags t ON t.id = st.tag_id '
      'WHERE st.screenshot_id = s.id AND instr(t.name_key, ?) > 0)) '
      'ORDER BY s.imported_at ${sort == LibrarySortOrder.newestFirst ? 'DESC' : 'ASC'}, '
      's.id ${sort == LibrarySortOrder.newestFirst ? 'DESC' : 'ASC'} '
      'LIMIT ? OFFSET ?',
      <Object?>[
        normalizedQuery,
        LifecycleStatus.ready.dbValue,
        ?categoryId,
        ?tagId,
        ?importedFromMs,
        ?importedToMs,
        ...folderArgs,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        limit,
        offset,
      ],
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Future<int> countSearchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
  }) async {
    _checkFolderScope(unfiledOnly, folderId);
    final String categoryClause =
        categoryId == null ? '' : 'AND s.category_id = ? ';
    final String favoriteClause = favoritesOnly ? 'AND s.is_favorite = 1 ' : '';
    final String tagFilterClause = tagId == null
        ? ''
        : 'AND EXISTS (SELECT 1 FROM $_screenshotTags fst '
              'WHERE fst.screenshot_id = s.id AND fst.tag_id = ?) ';
    final String dateFilterClause =
        '${importedFromMs == null ? '' : 'AND s.imported_at >= ? '}'
        '${importedToMs == null ? '' : 'AND s.imported_at < ? '}';
    final List<Object?> folderArgs = <Object?>[];
    final String folderClause = _folderWhereClause(
      prefix: 's.',
      folderId: folderId,
      unfiledOnly: unfiledOnly,
      includeDescendantFolders: includeDescendantFolders,
      args: folderArgs,
    );
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM $_screenshots s '
      'WHERE s.lifecycle_status = ? '
      '$categoryClause'
      '$favoriteClause'
      '$tagFilterClause'
      '$dateFilterClause'
      '$folderClause'
      'AND (instr(s.search_text, ?) > 0 OR instr(s.search_filename, ?) > 0 '
      'OR instr(s.search_display_name, ?) > 0 '
      'OR instr(s.search_note, ?) > 0 '
      'OR instr(s.search_legacy_category, ?) > 0 '
      'OR EXISTS (SELECT 1 FROM $_screenshotTags st '
      'JOIN $_tags t ON t.id = st.tag_id '
      'WHERE st.screenshot_id = s.id AND instr(t.name_key, ?) > 0))',
      <Object?>[
        LifecycleStatus.ready.dbValue,
        ?categoryId,
        ?tagId,
        ?importedFromMs,
        ?importedToMs,
        ...folderArgs,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
        normalizedQuery,
      ],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  @override
  Future<OcrStatusCounts> ocrStatusCounts() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT '
      'COUNT(*) AS total, '
      "COALESCE(SUM(CASE WHEN ocr_status = 'pending' THEN 1 ELSE 0 END), 0) AS pending, "
      "COALESCE(SUM(CASE WHEN ocr_status = 'processing' THEN 1 ELSE 0 END), 0) AS processing, "
      "COALESCE(SUM(CASE WHEN ocr_status = 'recognized' THEN 1 ELSE 0 END), 0) AS recognized, "
      "COALESCE(SUM(CASE WHEN ocr_status = 'no_text' THEN 1 ELSE 0 END), 0) AS no_text, "
      "COALESCE(SUM(CASE WHEN ocr_status = 'failed' THEN 1 ELSE 0 END), 0) AS failed "
      'FROM $_screenshots WHERE lifecycle_status = ?',
      <Object?>[LifecycleStatus.ready.dbValue],
    );
    final Map<String, Object?> r = rows.first;
    return OcrStatusCounts(
      total: (r['total'] as int?) ?? 0,
      pending: (r['pending'] as num?)?.toInt() ?? 0,
      processing: (r['processing'] as num?)?.toInt() ?? 0,
      recognized: (r['recognized'] as num?)?.toInt() ?? 0,
      noText: (r['no_text'] as num?)?.toInt() ?? 0,
      failed: (r['failed'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<List<CategoryCount>> categoryCounts() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT category_id, COUNT(*) AS c FROM $_screenshots '
      'WHERE lifecycle_status = ? GROUP BY category_id',
      <Object?>[LifecycleStatus.ready.dbValue],
    );
    return rows
        .map(
          (r) => CategoryCount(
            categoryId: r['category_id'] as int,
            count: (r['c'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<int> archiveBytesSum() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COALESCE(SUM(file_size_bytes), 0) AS total FROM $_screenshots '
      'WHERE lifecycle_status = ?',
      <Object?>[LifecycleStatus.ready.dbValue],
    );
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  // ---------------------------------------------------------------------------
  // OCR queue transitions
  // ---------------------------------------------------------------------------

  @override
  Future<List<Screenshot>> pendingOcr() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      where: 'lifecycle_status = ? AND ocr_status = ?',
      whereArgs: <Object?>[
        LifecycleStatus.ready.dbValue,
        OcrStatus.pending.dbValue,
      ],
      orderBy: 'imported_at ASC, id ASC',
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Future<int> resetInterruptedOcr(DateTime updatedAt) async {
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{
        'ocr_status': OcrStatus.pending.dbValue,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      where: 'lifecycle_status = ? AND ocr_status = ?',
      whereArgs: <Object?>[
        LifecycleStatus.ready.dbValue,
        OcrStatus.processing.dbValue,
      ],
    );
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<bool> claimForOcr(int id, DateTime updatedAt) async {
    final int count = await _db.rawUpdate(
      'UPDATE $_screenshots SET ocr_status = ?, '
      'ocr_attempts = ocr_attempts + 1, updated_at = ? '
      'WHERE id = ? AND lifecycle_status = ? AND ocr_status = ?',
      <Object?>[
        OcrStatus.processing.dbValue,
        updatedAt.toUtc().millisecondsSinceEpoch,
        id,
        LifecycleStatus.ready.dbValue,
        OcrStatus.pending.dbValue,
      ],
    );
    if (count == 1) notifyListeners();
    return count == 1;
  }

  @override
  Future<bool> completeOcr({
    required int id,
    required String rawText,
    required String normalizedText,
    required int categoryId,
    required DateTime updatedAt,
  }) async {
    final int ms = updatedAt.toUtc().millisecondsSinceEpoch;
    final bool changed = await _db.transaction<bool>((txn) async {
      final int updated = await txn.rawUpdate(
        'UPDATE $_screenshots SET ocr_text = ?, search_text = ?, '
        'ocr_status = ?, ocr_error_code = NULL, updated_at = ? '
        'WHERE id = ? AND lifecycle_status = ? AND ocr_status = ?',
        <Object?>[
          rawText,
          normalizedText,
          OcrStatus.recognized.dbValue,
          ms,
          id,
          LifecycleStatus.ready.dbValue,
          OcrStatus.processing.dbValue,
        ],
      );
      if (updated != 1) return false;
      await txn.rawUpdate(
        'UPDATE $_screenshots SET category_id = ? '
        'WHERE id = ? AND category_source = ? AND lifecycle_status = ?',
        <Object?>[
          categoryId,
          id,
          CategorySource.automatic.dbValue,
          LifecycleStatus.ready.dbValue,
        ],
      );
      return true;
    });
    if (changed) notifyListeners();
    return changed;
  }

  @override
  Future<bool> completeOcrNoText({
    required int id,
    required int fallbackCategoryId,
    required DateTime updatedAt,
  }) async {
    final int ms = updatedAt.toUtc().millisecondsSinceEpoch;
    final bool changed = await _db.transaction<bool>((txn) async {
      final int updated = await txn.rawUpdate(
        'UPDATE $_screenshots SET ocr_text = \'\', search_text = \'\', '
        'ocr_status = ?, ocr_error_code = NULL, updated_at = ? '
        'WHERE id = ? AND lifecycle_status = ? AND ocr_status = ?',
        <Object?>[
          OcrStatus.noText.dbValue,
          ms,
          id,
          LifecycleStatus.ready.dbValue,
          OcrStatus.processing.dbValue,
        ],
      );
      if (updated != 1) return false;
      await txn.rawUpdate(
        'UPDATE $_screenshots SET category_id = ? '
        'WHERE id = ? AND category_source = ? AND lifecycle_status = ?',
        <Object?>[
          fallbackCategoryId,
          id,
          CategorySource.automatic.dbValue,
          LifecycleStatus.ready.dbValue,
        ],
      );
      return true;
    });
    if (changed) notifyListeners();
    return changed;
  }

  @override
  Future<bool> markOcrFailed({
    required int id,
    required String errorCode,
    required DateTime updatedAt,
  }) async {
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{
        'ocr_status': OcrStatus.failed.dbValue,
        'ocr_error_code': errorCode,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      // Keeps existing ocr_text/search_text so previous recognized text stays
      // visible and searchable after a failed retry.
      where: 'id = ? AND lifecycle_status = ? AND ocr_status = ?',
      whereArgs: <Object?>[
        id,
        LifecycleStatus.ready.dbValue,
        OcrStatus.processing.dbValue,
      ],
    );
    if (count == 1) notifyListeners();
    return count == 1;
  }

  @override
  Future<bool> requeueFailedOcr(int id, DateTime updatedAt) async {
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{
        'ocr_status': OcrStatus.pending.dbValue,
        'ocr_error_code': null,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ? AND lifecycle_status = ? AND ocr_status = ?',
      whereArgs: <Object?>[
        id,
        LifecycleStatus.ready.dbValue,
        OcrStatus.failed.dbValue,
      ],
    );
    if (count == 1) notifyListeners();
    return count == 1;
  }

  // ---------------------------------------------------------------------------
  // Category override and deletion
  // ---------------------------------------------------------------------------

  @override
  Future<void> updateCategory(
    int id,
    int categoryId, {
    required bool manual,
    DateTime? updatedAt,
  }) async {
    await _db.transaction<void>((txn) async {
      final int ms = (updatedAt ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
      await txn.update(
        _screenshots,
        <String, Object?>{
          'category_id': categoryId,
          'category_source':
              (manual ? CategorySource.manual : CategorySource.automatic)
                  .dbValue,
          'updated_at': ms,
        },
        where: 'id = ? AND lifecycle_status = ?',
        whereArgs: <Object?>[id, LifecycleStatus.ready.dbValue],
      );
    });
    notifyListeners();
  }

  @override
  Future<void> updateDisplayName(
    int id,
    String? displayName, {
    required DateTime updatedAt,
  }) async {
    final String? trimmed = displayName?.trim();
    final String searchName =
        (trimmed == null || trimmed.isEmpty) ? '' : normalizeText(trimmed);
    await _db.update(
      _screenshots,
      <String, Object?>{
        'display_name': (trimmed == null || trimmed.isEmpty) ? null : trimmed,
        'search_display_name': searchName,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ? AND lifecycle_status = ?',
      whereArgs: <Object?>[id, LifecycleStatus.ready.dbValue],
    );
    notifyListeners();
  }

  @override
  Future<void> setFavorite(
    int id,
    bool favorite, {
    required DateTime updatedAt,
  }) async {
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{
        'is_favorite': favorite ? 1 : 0,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ? AND lifecycle_status = ?',
      whereArgs: <Object?>[id, LifecycleStatus.ready.dbValue],
    );
    if (count > 0) notifyListeners();
  }

  @override
  Future<int> setFavoriteMany(
    List<int> ids,
    bool favorite, {
    required DateTime updatedAt,
  }) async {
    if (ids.isEmpty) return 0;
    final int ms = updatedAt.toUtc().millisecondsSinceEpoch;
    final String placeholders = List<String>.filled(ids.length, '?').join(',');
    final int count = await _db.transaction<int>((txn) async {
      return txn.rawUpdate(
        'UPDATE $_screenshots SET is_favorite = ?, updated_at = ? '
        'WHERE lifecycle_status = ? AND id IN ($placeholders)',
        <Object?>[
          favorite ? 1 : 0,
          ms,
          LifecycleStatus.ready.dbValue,
          ...ids,
        ],
      );
    });
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<int> updateCategoryMany(
    List<int> ids,
    int categoryId, {
    required DateTime updatedAt,
  }) async {
    if (ids.isEmpty) return 0;
    final int ms = updatedAt.toUtc().millisecondsSinceEpoch;
    final String placeholders = List<String>.filled(ids.length, '?').join(',');
    final int count = await _db.transaction<int>((txn) async {
      return txn.rawUpdate(
        'UPDATE $_screenshots SET category_id = ?, category_source = ?, '
        'updated_at = ? WHERE lifecycle_status = ? AND id IN ($placeholders)',
        <Object?>[
          categoryId,
          CategorySource.manual.dbValue,
          ms,
          LifecycleStatus.ready.dbValue,
          ...ids,
        ],
      );
    });
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<void> updatePersonalNote(
    int id,
    String note, {
    required DateTime updatedAt,
  }) async {
    final String trimmed = note.trim();
    final String normalized = trimmed.isEmpty ? '' : normalizeText(trimmed);
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{
        'personal_note': trimmed,
        'search_note': normalized,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ? AND lifecycle_status = ?',
      whereArgs: <Object?>[id, LifecycleStatus.ready.dbValue],
    );
    if (count > 0) notifyListeners();
  }

  @override
  Future<bool> markDeleting(int id, DateTime updatedAt) async {
    final int count = await _db.update(
      _screenshots,
      <String, Object?>{
        'lifecycle_status': LifecycleStatus.deleting.dbValue,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ? AND lifecycle_status = ?',
      whereArgs: <Object?>[id, LifecycleStatus.ready.dbValue],
    );
    if (count == 1) notifyListeners();
    return count == 1;
  }

  @override
  Future<void> removeRecord(int id) async {
    await _db.delete(_screenshots, where: 'id = ?', whereArgs: <Object?>[id]);
    notifyListeners();
  }

  @override
  Future<List<String>> allImagePaths() async {
    final List<Map<String, Object?>> rows = await _db.query(
      _screenshots,
      columns: <String>['image_path'],
    );
    return rows.map((r) => r['image_path'] as String).toList(growable: false);
  }
}
