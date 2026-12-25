import 'package:flutter/foundation.dart' hide Category;
import 'package:resibobai/core/utils/category_rules.dart';
import 'package:resibobai/core/utils/folder_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/models/tag.dart';
import 'package:resibobai/data/repositories/screenshot_repository.dart';

/// In-memory test double for [ScreenshotRepository]. Test use only; never
/// wired into production. Mirrors the documented SQL behavior for filtering,
/// sorting, literal substring search and conditional OCR updates.
class FakeScreenshotRepository extends ChangeNotifier
    implements ScreenshotRepository {
  FakeScreenshotRepository({List<Screenshot>? initial}) {
    if (initial != null) {
      for (final Screenshot s in initial) {
        _rows.add(s);
        if (s.id >= _nextId) _nextId = s.id + 1;
      }
    }
  }

  final List<Screenshot> _rows = <Screenshot>[];
  int _nextId = 1;
  final List<Category> _categories = List<Category>.of(Category.seeds);
  final List<Folder> _folders = <Folder>[];
  int _nextFolderId = 1;
  final List<Tag> _tags = <Tag>[];
  final Map<int, Set<int>> _tagLinks = <int, Set<int>>{};
  int _nextTagId = 1;

  List<Screenshot> get rows => List<Screenshot>.unmodifiable(_rows);

  bool _hasTagMatch(Screenshot s, String query) {
    if (query.isEmpty) return false;
    final Set<int>? links = _tagLinks[s.id];
    if (links == null) return false;
    for (final Tag t in _tags) {
      if (links.contains(t.id) && nameKeyFor(t.name).contains(query)) {
        return true;
      }
    }
    return false;
  }

  String? _matchedTag(Screenshot s, String query) {
    if (query.isEmpty) return null;
    final Set<int>? links = _tagLinks[s.id];
    if (links == null) return null;
    final List<Tag> ordered = List<Tag>.of(_tags)
      ..sort((a, b) => a.id.compareTo(b.id));
    for (final Tag t in ordered) {
      if (links.contains(t.id) && nameKeyFor(t.name).contains(query)) {
        return t.name;
      }
    }
    return null;
  }

  bool _linkedToTag(int screenshotId, int? tagId) =>
      tagId == null || (_tagLinks[screenshotId]?.contains(tagId) ?? false);

  String? _categoryName(int id) {
    for (final Category c in _categories) {
      if (c.id == id) return c.name;
    }
    return null;
  }

  Screenshot _labeled(Screenshot s) =>
      s.copyWith(categoryLabel: _categoryName(s.categoryId));

  List<Category> _orderedCategories() {
    final List<Category> sorted = List<Category>.of(_categories)
      ..sort((a, b) {
        final int aOther = a.id == Category.othersId ? 1 : 0;
        final int bOther = b.id == Category.othersId ? 1 : 0;
        if (aOther != bOther) return aOther - bOther;
        final int order = a.sortOrder.compareTo(b.sortOrder);
        return order != 0 ? order : a.id.compareTo(b.id);
      });
    return sorted;
  }

  void addForTest(Screenshot screenshot) {
    final int existing = _index(screenshot.id);
    if (existing >= 0) {
      _rows[existing] = screenshot;
    } else {
      _rows.add(screenshot);
      if (screenshot.id >= _nextId) _nextId = screenshot.id + 1;
    }
    notifyListeners();
  }

  int _index(int id) => _rows.indexWhere((s) => s.id == id);

  @override
  Future<List<Category>> categories() async => _orderedCategories();

  @override
  Future<Category> createCategory(String name) async {
    final String trimmed = name.trim();
    final String? error = validateCategoryName(trimmed);
    if (error != null) throw StateError('Invalid category name');
    final String key = nameKeyFor(trimmed);
    if (_categories.any((c) => nameKeyFor(c.name) == key)) {
      throw StateError('Duplicate category name');
    }
    int maxId = 0;
    int maxOrder = 0;
    for (final Category c in _categories) {
      if (c.id > maxId) maxId = c.id;
      if (c.sortOrder > maxOrder) maxOrder = c.sortOrder;
    }
    final int id = maxId < 100 ? 100 : maxId + 1;
    final Category created = Category(
      id: id,
      name: trimmed,
      sortOrder: maxOrder + 1,
      isBuiltIn: false,
    );
    _categories.add(created);
    notifyListeners();
    return created;
  }

  @override
  Future<void> renameCategory(int id, String name) async {
    final int i = _categories.indexWhere((c) => c.id == id);
    if (i < 0) throw StateError('Unknown category');
    if (_categories[i].isBuiltIn) {
      throw StateError('Built-in categories cannot be renamed');
    }
    final String trimmed = name.trim();
    final String? error = validateCategoryName(trimmed);
    if (error != null) throw StateError('Invalid category name');
    final String key = nameKeyFor(trimmed);
    if (_categories.any((c) => c.id != id && nameKeyFor(c.name) == key)) {
      throw StateError('Duplicate category name');
    }
    final Category old = _categories[i];
    _categories[i] = Category(
      id: old.id,
      name: trimmed,
      sortOrder: old.sortOrder,
      isBuiltIn: false,
    );
    notifyListeners();
  }

  @override
  Future<int> deleteCategory(int id) async {
    final Category? category = _categories
        .where((c) => c.id == id)
        .firstOrNull;
    if (category == null) throw StateError('Unknown category');
    if (category.isBuiltIn) {
      throw StateError('Built-in categories cannot be deleted');
    }
    int moved = 0;
    for (int i = 0; i < _rows.length; i++) {
      if (_rows[i].categoryId == id) {
        _rows[i] = _rows[i].copyWith(
          categoryId: Category.othersId,
          categorySource: CategorySource.manual,
        );
        moved++;
      }
    }
    _categories.removeWhere((c) => c.id == id);
    notifyListeners();
    return moved;
  }

  @override
  Future<int> countForCategory(int categoryId) async =>
      _rows.where((s) => s.categoryId == categoryId).length;

  // -------------------------------------------------------------------------
  // Virtual folders (mirrors the SQLite contract for host tests)
  // -------------------------------------------------------------------------

  static DateTime _utc(DateTime? now) => (now ?? DateTime.now().toUtc()).toUtc();

  int _folderIndex(int id) => _folders.indexWhere((f) => f.id == id);

  Folder _folderById(int id) {
    final int i = _folderIndex(id);
    if (i < 0) throw StateError('Unknown folder');
    return _folders[i];
  }

  List<Folder> _sortedFolders(Iterable<Folder> source) {
    return List<Folder>.of(source)..sort((a, b) {
      final int byKey = folderNameKeyFor(a.name).compareTo(
        folderNameKeyFor(b.name),
      );
      return byKey != 0 ? byKey : a.id.compareTo(b.id);
    });
  }

  int _folderDepthFromParent(int? parentId) {
    int depth = 0;
    int? current = parentId;
    final Set<int> seen = <int>{};
    while (current != null) {
      if (!seen.add(current)) throw StateError('Invalid folder hierarchy');
      final int i = _folderIndex(current);
      if (i < 0) throw StateError('Unknown parent folder');
      depth++;
      current = _folders[i].parentId;
    }
    return depth;
  }

  int _folderSubtreeHeight(int id, Set<int> path) {
    if (!path.add(id)) throw StateError('Invalid folder hierarchy');
    int childHeight = 0;
    for (final Folder f in _folders) {
      if (f.parentId != id) continue;
      final int h = _folderSubtreeHeight(f.id, path);
      if (h > childHeight) childHeight = h;
    }
    path.remove(id);
    return 1 + childHeight;
  }

  bool _folderWouldCycle(int folderId, int? newParentId) {
    int? current = newParentId;
    final Set<int> seen = <int>{};
    while (current != null) {
      if (current == folderId) return true;
      if (!seen.add(current)) throw StateError('Invalid folder hierarchy');
      final int i = _folderIndex(current);
      if (i < 0) throw StateError('Unknown parent folder');
      current = _folders[i].parentId;
    }
    return false;
  }

  List<String> _folderSiblingNames(
    int? parentId,
    String key, {
    int? excludeId,
  }) {
    final List<Folder> matches = _folders
        .where(
          (f) =>
              f.parentId == parentId &&
              folderNameKeyFor(f.name) == key &&
              f.id != excludeId,
        )
        .toList();
    return _sortedFolders(matches).map((f) => f.name).toList(growable: false);
  }

  String _validatedFolderKey(String name) {
    final String trimmed = name.trim();
    if (validateFolderName(trimmed) != null) {
      throw StateError('Invalid folder name');
    }
    return folderNameKeyFor(trimmed);
  }

  @override
  Future<List<Folder>> allFolders() async => _sortedFolders(_folders);

  @override
  Future<List<Folder>> childFolders(int? parentId) async => _sortedFolders(
    _folders.where((f) => f.parentId == parentId),
  );

  @override
  Future<List<Folder>> folderPath(int folderId) async {
    final List<Folder> path = <Folder>[];
    final Set<int> seen = <int>{};
    int? current = folderId;
    while (current != null) {
      if (!seen.add(current)) throw StateError('Invalid folder hierarchy');
      final int i = _folderIndex(current);
      if (i < 0) break;
      path.insert(0, _folders[i]);
      current = _folders[i].parentId;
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
    final String key = _validatedFolderKey(trimmed);
    final int parentDepth = _folderDepthFromParent(parentId);
    if (parentDepth + 1 > maxFolderDepth) {
      throw StateError('Maximum folder depth reached');
    }
    if (_folderSiblingNames(parentId, key).isNotEmpty) {
      throw StateError('Duplicate folder name');
    }
    final DateTime ms = _utc(now);
    final Folder created = Folder(
      id: _nextFolderId++,
      parentId: parentId,
      name: trimmed,
      createdAt: ms,
      updatedAt: ms,
    );
    _folders.add(created);
    notifyListeners();
    return created;
  }

  @override
  Future<void> renameFolder(int id, String name, {DateTime? now}) async {
    final String trimmed = name.trim();
    final String key = _validatedFolderKey(trimmed);
    final Folder folder = _folderById(id);
    if (_folderSiblingNames(folder.parentId, key, excludeId: id).isNotEmpty) {
      throw StateError('Duplicate folder name');
    }
    final int i = _folderIndex(id);
    _folders[i] = Folder(
      id: folder.id,
      parentId: folder.parentId,
      name: trimmed,
      createdAt: folder.createdAt,
      updatedAt: _utc(now),
    );
    notifyListeners();
  }

  @override
  Future<void> moveFolder(int id, int? newParentId, {DateTime? now}) async {
    final Folder folder = _folderById(id);
    if (folder.parentId == newParentId) return;
    if (_folderWouldCycle(id, newParentId)) {
      throw StateError('Cannot move a folder into itself or its descendant');
    }
    final int parentDepth = _folderDepthFromParent(newParentId);
    final int height = _folderSubtreeHeight(id, <int>{});
    if (parentDepth + height > maxFolderDepth) {
      throw StateError('Maximum folder depth reached');
    }
    final List<String> conflicts = _folderSiblingNames(
      newParentId,
      folderNameKeyFor(folder.name),
      excludeId: id,
    );
    if (conflicts.isNotEmpty) throw FolderConflictException(conflicts);
    final int i = _folderIndex(id);
    _folders[i] = Folder(
      id: folder.id,
      parentId: newParentId,
      name: folder.name,
      createdAt: folder.createdAt,
      updatedAt: _utc(now),
    );
    notifyListeners();
  }

  @override
  Future<List<String>> folderMoveConflicts(int id, int? newParentId) async {
    final Folder folder = _folderById(id);
    if (folder.parentId == newParentId) return const <String>[];
    if (_folderWouldCycle(id, newParentId)) {
      throw StateError('Cannot move a folder into itself or its descendant');
    }
    _folderDepthFromParent(newParentId);
    return _folderSiblingNames(
      newParentId,
      folderNameKeyFor(folder.name),
      excludeId: id,
    );
  }

  List<String> _deleteConflicts(Folder folder) {
    final List<String> conflicts = <String>[];
    final List<Folder> children = _sortedFolders(
      _folders.where((f) => f.parentId == folder.id),
    );
    for (final Folder child in children) {
      final bool clash = _folders.any(
        (f) =>
            f.id != folder.id &&
            f.parentId == folder.parentId &&
            folderNameKeyFor(f.name) == folderNameKeyFor(child.name),
      );
      if (clash) conflicts.add(child.name);
    }
    return conflicts;
  }

  @override
  Future<List<String>> folderDeleteConflicts(int id) async =>
      _deleteConflicts(_folderById(id));

  @override
  Future<FolderDeleteResult> deleteFolder(int id, {DateTime? now}) async {
    final Folder folder = _folderById(id);
    final List<String> conflicts = _deleteConflicts(folder);
    if (conflicts.isNotEmpty) throw FolderConflictException(conflicts);
    final DateTime ms = _utc(now);
    int movedScreenshots = 0;
    for (int i = 0; i < _rows.length; i++) {
      if (_rows[i].folderId == id) {
        _rows[i] = _rows[i].copyWith(folderId: folder.parentId, updatedAt: ms);
        movedScreenshots++;
      }
    }
    int movedSubfolders = 0;
    for (int i = 0; i < _folders.length; i++) {
      if (_folders[i].parentId == id) {
        final Folder child = _folders[i];
        _folders[i] = Folder(
          id: child.id,
          parentId: folder.parentId,
          name: child.name,
          createdAt: child.createdAt,
          updatedAt: ms,
        );
        movedSubfolders++;
      }
    }
    _folders.removeWhere((f) => f.id == id);
    notifyListeners();
    return FolderDeleteResult(
      movedScreenshots: movedScreenshots,
      movedSubfolders: movedSubfolders,
      destinationParentId: folder.parentId,
    );
  }

  @override
  Future<void> moveScreenshotToFolder(
    int screenshotId,
    int? folderId, {
    DateTime? updatedAt,
  }) async {
    if (folderId != null) _folderById(folderId);
    final int i = _index(screenshotId);
    if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.ready) {
      throw StateError('Screenshot not available');
    }
    _rows[i] = _rows[i].copyWith(
      folderId: folderId,
      updatedAt: _utc(updatedAt),
    );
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
    if (folderId != null) _folderById(folderId);
    final DateTime ms = _utc(updatedAt);
    int count = 0;
    for (final int id in ids.toSet()) {
      final int i = _index(id);
      if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.ready) continue;
      _rows[i] = _rows[i].copyWith(folderId: folderId, updatedAt: ms);
      count++;
    }
    if (count > 0) notifyListeners();
    return count;
  }

  List<int> _folderSubtreeIdsRaw(int folderId) {
    final List<int> result = <int>[];
    final Set<int> seen = <int>{};
    void visit(int id) {
      if (!seen.add(id)) return;
      result.add(id);
      for (final Folder f in _folders) {
        if (f.parentId == id) visit(f.id);
      }
    }

    visit(folderId);
    return result;
  }

  @override
  Future<List<int>> folderSubtreeIds(int folderId) async {
    final List<int> ids = _folderSubtreeIdsRaw(folderId)..sort();
    return ids;
  }

  @override
  Future<FolderCounts> folderCounts(int folderId) async {
    _folderById(folderId);
    final Set<int> subtree = _folderSubtreeIdsRaw(folderId).toSet();
    int direct = 0;
    int recursive = 0;
    for (final Screenshot s in _rows) {
      if (s.lifecycleStatus != LifecycleStatus.ready) continue;
      if (s.folderId == folderId) direct++;
      if (s.folderId != null && subtree.contains(s.folderId)) recursive++;
    }
    final int directFolders = _folders.where((f) => f.parentId == folderId).length;
    return FolderCounts(
      folderId: folderId,
      directScreenshots: direct,
      recursiveScreenshots: recursive,
      directSubfolders: directFolders,
      recursiveSubfolders: subtree.length - 1,
    );
  }

  @override
  Future<int> unfiledCount() async => _rows
      .where(
        (s) =>
            s.lifecycleStatus == LifecycleStatus.ready && s.folderId == null,
      )
      .length;

  bool _inFolderScope(
    Screenshot s,
    int? folderId,
    bool unfiledOnly,
    bool includeDescendants,
  ) {
    if (unfiledOnly) return s.folderId == null;
    if (folderId == null) return true;
    if (s.folderId == folderId) return true;
    if (!includeDescendants || s.folderId == null) return false;
    return _folderSubtreeIdsRaw(folderId).contains(s.folderId);
  }

  void _checkFolderScope(bool unfiledOnly, int? folderId) {
    if (unfiledOnly && folderId != null) {
      throw ArgumentError('Cannot combine unfiledOnly and folderId');
    }
  }

  @override
  Future<List<Tag>> tags() async {
    final List<Tag> sorted = List<Tag>.of(_tags)
      ..sort((a, b) {
        final int byKey = nameKeyFor(a.name).compareTo(nameKeyFor(b.name));
        return byKey != 0 ? byKey : a.id.compareTo(b.id);
      });
    return sorted;
  }

  @override
  Future<List<Tag>> tagsForScreenshot(int screenshotId) async {
    final Set<int> links = _tagLinks[screenshotId] ?? <int>{};
    return _tags.where((t) => links.contains(t.id)).toList()
      ..sort((a, b) {
        final int byKey = nameKeyFor(a.name).compareTo(nameKeyFor(b.name));
        return byKey != 0 ? byKey : a.id.compareTo(b.id);
      });
  }

  @override
  Future<Tag> createTag(String name) async {
    final String trimmed = name.trim();
    if (validateTagName(trimmed) != null) {
      throw StateError('Invalid tag name');
    }
    final String key = nameKeyFor(trimmed);
    if (_tags.any((t) => nameKeyFor(t.name) == key)) {
      throw StateError('Duplicate tag name');
    }
    final Tag created = Tag(id: _nextTagId++, name: trimmed);
    _tags.add(created);
    notifyListeners();
    return created;
  }

  @override
  Future<void> renameTag(int id, String name) async {
    final int i = _tags.indexWhere((t) => t.id == id);
    if (i < 0) throw StateError('Unknown tag');
    final String trimmed = name.trim();
    if (validateTagName(trimmed) != null) {
      throw StateError('Invalid tag name');
    }
    final String key = nameKeyFor(trimmed);
    if (_tags.any((t) => t.id != id && nameKeyFor(t.name) == key)) {
      throw StateError('Duplicate tag name');
    }
    _tags[i] = Tag(id: id, name: trimmed);
    notifyListeners();
  }

  @override
  Future<int> deleteTag(int id) async {
    final int affected = _tagLinks.values
        .where((set) => set.contains(id))
        .length;
    for (final Set<int> set in _tagLinks.values) {
      set.remove(id);
    }
    _tags.removeWhere((t) => t.id == id);
    notifyListeners();
    return affected;
  }

  @override
  Future<void> attachTag(int screenshotId, int tagId) async {
    final int i = _index(screenshotId);
    if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.ready) {
      throw StateError('Screenshot not available');
    }
    final Set<int> links = _tagLinks.putIfAbsent(screenshotId, () => <int>{});
    if (links.contains(tagId)) return;
    if (links.length >= 20) throw StateError('Tag limit reached');
    links.add(tagId);
    notifyListeners();
  }

  @override
  Future<void> detachTag(int screenshotId, int tagId) async {
    _tagLinks[screenshotId]?.remove(tagId);
    notifyListeners();
  }

  @override
  Future<List<TagCount>> tagCounts() async {
    final List<Tag> sorted = await tags();
    return sorted
        .map(
          (t) => TagCount(
            tag: t,
            count: _tagLinks.values.where((s) => s.contains(t.id)).length,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<Screenshot?> getById(int id) async {
    final int i = _index(id);
    return i < 0 ? null : _labeled(_rows[i]);
  }

  @override
  Future<int> createImporting({
    required String imagePath,
    required String originalFilename,
    required DateTime importedAt,
    int? folderId,
  }) async {
    if (folderId != null) _folderById(folderId);
    final int id = _nextId++;
    _rows.add(
      Screenshot(
        id: id,
        imagePath: imagePath,
        originalFilename: originalFilename,
        folderId: folderId,
        categoryId: Category.othersId,
        categorySource: CategorySource.automatic,
        ocrText: '',
        searchText: '',
        ocrStatus: OcrStatus.pending,
        ocrErrorCode: null,
        ocrAttempts: 0,
        importedAt: importedAt.toUtc(),
        updatedAt: importedAt.toUtc(),
        fileSizeBytes: 0,
        lifecycleStatus: LifecycleStatus.importing,
        searchFilename: normalizeFilename(originalFilename),
      ),
    );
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
    final int i = _index(id);
    if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.importing) return;
    _rows[i] = _rows[i].copyWith(
      lifecycleStatus: LifecycleStatus.ready,
      ocrStatus: OcrStatus.pending,
      fileSizeBytes: fileSizeBytes,
      contentSha256: contentSha256,
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
  }

  @override
  Future<void> setContentSha256(int id, String sha256) async {
    final int i = _index(id);
    if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.ready) return;
    if (_rows[i].contentSha256 != null) return;
    _rows[i] = _rows[i].copyWith(contentSha256: sha256);
    notifyListeners();
  }

  @override
  Future<List<Screenshot>> screenshotsMissingHash({required int limit}) async =>
      _rows
          .where(
            (s) =>
                s.lifecycleStatus == LifecycleStatus.ready &&
                s.contentSha256 == null,
          )
          .take(limit)
          .toList(growable: false);

  @override
  Future<List<Screenshot>> readyBySize(int sizeBytes) async => _rows
      .where(
        (s) =>
            s.lifecycleStatus == LifecycleStatus.ready &&
            s.fileSizeBytes == sizeBytes,
      )
      .toList(growable: false);

  @override
  Future<void> removeIncomplete(int id) async {
    final int i = _index(id);
    if (i >= 0 && _rows[i].lifecycleStatus == LifecycleStatus.importing) {
      _rows.removeAt(i);
      _tagLinks.remove(id);
      notifyListeners();
    }
  }

  @override
  Future<List<Screenshot>> importingScreenshots() async =>
      _rows.where((s) => s.lifecycleStatus == LifecycleStatus.importing).toList();

  @override
  Future<List<Screenshot>> deletingScreenshots() async =>
      _rows.where((s) => s.lifecycleStatus == LifecycleStatus.deleting).toList();

  int _compare(Screenshot a, Screenshot b, LibrarySortOrder sort) {
    final int byTime = a.importedAt.compareTo(b.importedAt);
    final int byId = a.id.compareTo(b.id);
    final int base = byTime != 0 ? byTime : byId;
    return sort == LibrarySortOrder.newestFirst ? -base : base;
  }

  bool _inDateRange(Screenshot s, int? fromMs, int? toMs) {
    final int ms = s.importedAt.toUtc().millisecondsSinceEpoch;
    if (fromMs != null && ms < fromMs) return false;
    if (toMs != null && ms >= toMs) return false;
    return true;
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
    final List<Screenshot> list = _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              (categoryId == null || s.categoryId == categoryId) &&
              (!favoritesOnly || s.isFavorite) &&
              _linkedToTag(s.id, tagId) &&
              _inDateRange(s, importedFromMs, importedToMs) &&
              _inFolderScope(
                s,
                folderId,
                unfiledOnly,
                includeDescendantFolders,
              ),
        )
        .map(
          (s) => _labeled(s.copyWith(ocrText: '', searchText: '')),
        )
        .toList();
    list.sort((a, b) => _compare(a, b, sort));
    if (offset >= list.length) return const <Screenshot>[];
    return list.skip(offset).take(limit).toList();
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
    return _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              (categoryId == null || s.categoryId == categoryId) &&
              (!favoritesOnly || s.isFavorite) &&
              _linkedToTag(s.id, tagId) &&
              _inDateRange(s, importedFromMs, importedToMs) &&
              _inFolderScope(
                s,
                folderId,
                unfiledOnly,
                includeDescendantFolders,
              ),
        )
        .length;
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
    final List<Screenshot> list = _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              (categoryId == null || s.categoryId == categoryId) &&
              (!favoritesOnly || s.isFavorite) &&
              _linkedToTag(s.id, tagId) &&
              _inDateRange(s, importedFromMs, importedToMs) &&
              _inFolderScope(
                s,
                folderId,
                unfiledOnly,
                includeDescendantFolders,
              ) &&
              (s.searchText.contains(normalizedQuery) ||
                  s.searchFilename.contains(normalizedQuery) ||
                  s.searchDisplayName.contains(normalizedQuery) ||
                  s.searchNote.contains(normalizedQuery) ||
                  _hasTagMatch(s, normalizedQuery)),
        )
        .map(
          (s) => _labeled(s).copyWith(
            matchedTagName: _matchedTag(s, normalizedQuery),
          ),
        )
        .toList();
    list.sort((a, b) => _compare(a, b, sort));
    if (offset >= list.length) return const <Screenshot>[];
    return list.skip(offset).take(limit).toList();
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
    return _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              (categoryId == null || s.categoryId == categoryId) &&
              (!favoritesOnly || s.isFavorite) &&
              _linkedToTag(s.id, tagId) &&
              _inDateRange(s, importedFromMs, importedToMs) &&
              _inFolderScope(
                s,
                folderId,
                unfiledOnly,
                includeDescendantFolders,
              ) &&
              (s.searchText.contains(normalizedQuery) ||
                  s.searchFilename.contains(normalizedQuery) ||
                  s.searchDisplayName.contains(normalizedQuery) ||
                  s.searchNote.contains(normalizedQuery) ||
                  _hasTagMatch(s, normalizedQuery)),
        )
        .length;
  }

  @override
  Future<OcrStatusCounts> ocrStatusCounts() async {
    final Iterable<Screenshot> ready =
        _rows.where((s) => s.lifecycleStatus == LifecycleStatus.ready);
    return OcrStatusCounts(
      total: ready.length,
      pending: ready.where((s) => s.ocrStatus == OcrStatus.pending).length,
      processing: ready.where((s) => s.ocrStatus == OcrStatus.processing).length,
      recognized: ready.where((s) => s.ocrStatus == OcrStatus.recognized).length,
      noText: ready.where((s) => s.ocrStatus == OcrStatus.noText).length,
      failed: ready.where((s) => s.ocrStatus == OcrStatus.failed).length,
    );
  }

  @override
  Future<List<CategoryCount>> categoryCounts() async {
    final Map<int, int> counts = <int, int>{};
    for (final Screenshot s in _rows) {
      if (s.lifecycleStatus != LifecycleStatus.ready) continue;
      counts[s.categoryId] = (counts[s.categoryId] ?? 0) + 1;
    }
    return counts.entries
        .map((e) => CategoryCount(categoryId: e.key, count: e.value))
        .toList();
  }

  @override
  Future<List<Screenshot>> pendingOcr() async {
    final List<Screenshot> list = _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              s.ocrStatus == OcrStatus.pending,
        )
        .toList();
    list.sort((a, b) {
      final int c = a.importedAt.compareTo(b.importedAt);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return list;
  }

  @override
  Future<int> resetInterruptedOcr(DateTime updatedAt) async {
    int count = 0;
    for (int i = 0; i < _rows.length; i++) {
      final Screenshot s = _rows[i];
      if (s.lifecycleStatus == LifecycleStatus.ready &&
          s.ocrStatus == OcrStatus.processing) {
        _rows[i] = s.copyWith(
          ocrStatus: OcrStatus.pending,
          updatedAt: updatedAt.toUtc(),
        );
        count++;
      }
    }
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<bool> claimForOcr(int id, DateTime updatedAt) async {
    final int i = _index(id);
    if (i < 0) return false;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready ||
        s.ocrStatus != OcrStatus.pending) {
      return false;
    }
    _rows[i] = s.copyWith(
      ocrStatus: OcrStatus.processing,
      ocrAttempts: s.ocrAttempts + 1,
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> completeOcr({
    required int id,
    required String rawText,
    required String normalizedText,
    required int categoryId,
    required DateTime updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return false;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready ||
        s.ocrStatus != OcrStatus.processing) {
      return false;
    }
    _rows[i] = s.copyWith(
      ocrText: rawText,
      searchText: normalizedText,
      ocrStatus: OcrStatus.recognized,
      clearOcrErrorCode: true,
      updatedAt: updatedAt.toUtc(),
      categoryId: s.categorySource == CategorySource.automatic
          ? categoryId
          : s.categoryId,
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> completeOcrNoText({
    required int id,
    required int fallbackCategoryId,
    required DateTime updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return false;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready ||
        s.ocrStatus != OcrStatus.processing) {
      return false;
    }
    _rows[i] = s.copyWith(
      ocrText: '',
      searchText: '',
      ocrStatus: OcrStatus.noText,
      clearOcrErrorCode: true,
      updatedAt: updatedAt.toUtc(),
      categoryId: s.categorySource == CategorySource.automatic
          ? fallbackCategoryId
          : s.categoryId,
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> markOcrFailed({
    required int id,
    required String errorCode,
    required DateTime updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return false;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready ||
        s.ocrStatus != OcrStatus.processing) {
      return false;
    }
    _rows[i] = s.copyWith(
      ocrStatus: OcrStatus.failed,
      ocrErrorCode: errorCode,
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> requeueFailedOcr(int id, DateTime updatedAt) async {
    final int i = _index(id);
    if (i < 0) return false;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready ||
        s.ocrStatus != OcrStatus.failed) {
      return false;
    }
    _rows[i] = s.copyWith(
      ocrStatus: OcrStatus.pending,
      clearOcrErrorCode: true,
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
    return true;
  }

  @override
  Future<void> updateCategory(
    int id,
    int categoryId, {
    required bool manual,
    DateTime? updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready) return;
    _rows[i] = s.copyWith(
      categoryId: categoryId,
      categorySource: manual ? CategorySource.manual : CategorySource.automatic,
      updatedAt: (updatedAt ?? DateTime.now().toUtc()).toUtc(),
    );
    notifyListeners();
  }

  @override
  Future<void> updateDisplayName(
    int id,
    String? displayName, {
    required DateTime updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready) return;
    final String? trimmed = displayName?.trim();
    final bool hasName = trimmed != null && trimmed.isNotEmpty;
    _rows[i] = s.copyWith(
      displayName: hasName ? trimmed : null,
      searchDisplayName: hasName ? normalizeText(trimmed) : '',
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
  }

  @override
  Future<void> setFavorite(
    int id,
    bool favorite, {
    required DateTime updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready) return;
    _rows[i] = s.copyWith(
      isFavorite: favorite,
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
  }

  @override
  Future<int> setFavoriteMany(
    List<int> ids,
    bool favorite, {
    required DateTime updatedAt,
  }) async {
    int count = 0;
    for (final int id in ids.toSet()) {
      final int i = _index(id);
      if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.ready) continue;
      _rows[i] = _rows[i].copyWith(
        isFavorite: favorite,
        updatedAt: updatedAt.toUtc(),
      );
      count++;
    }
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<int> updateCategoryMany(
    List<int> ids,
    int categoryId, {
    required DateTime updatedAt,
  }) async {
    int count = 0;
    for (final int id in ids.toSet()) {
      final int i = _index(id);
      if (i < 0 || _rows[i].lifecycleStatus != LifecycleStatus.ready) continue;
      _rows[i] = _rows[i].copyWith(
        categoryId: categoryId,
        categorySource: CategorySource.manual,
        updatedAt: updatedAt.toUtc(),
      );
      count++;
    }
    if (count > 0) notifyListeners();
    return count;
  }

  @override
  Future<void> updatePersonalNote(
    int id,
    String note, {
    required DateTime updatedAt,
  }) async {
    final int i = _index(id);
    if (i < 0) return;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready) return;
    final String trimmed = note.trim();
    _rows[i] = s.copyWith(
      personalNote: trimmed,
      searchNote: trimmed.isEmpty ? '' : normalizeText(trimmed),
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
  }

  @override
  Future<bool> markDeleting(int id, DateTime updatedAt) async {
    final int i = _index(id);
    if (i < 0) return false;
    final Screenshot s = _rows[i];
    if (s.lifecycleStatus != LifecycleStatus.ready) return false;
    _rows[i] = s.copyWith(
      lifecycleStatus: LifecycleStatus.deleting,
      updatedAt: updatedAt.toUtc(),
    );
    notifyListeners();
    return true;
  }

  @override
  Future<void> removeRecord(int id) async {
    _rows.removeWhere((s) => s.id == id);
    _tagLinks.remove(id);
    notifyListeners();
  }

  @override
  Future<int> archiveBytesSum() async => _rows
      .where((s) => s.lifecycleStatus == LifecycleStatus.ready)
      .fold<int>(0, (sum, s) => sum + s.fileSizeBytes);

  @override
  Future<List<String>> allImagePaths() async =>
      _rows.map((s) => s.imagePath).toList(growable: false);
}
