import 'package:flutter/foundation.dart' hide Category;
import 'package:resibobai/core/utils/category_rules.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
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
  }) async {
    final int id = _nextId++;
    _rows.add(
      Screenshot(
        id: id,
        imagePath: imagePath,
        originalFilename: originalFilename,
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
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  }) async {
    final List<Screenshot> list = _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              (categoryId == null || s.categoryId == categoryId) &&
              (!favoritesOnly || s.isFavorite) &&
              _linkedToTag(s.id, tagId) &&
              _inDateRange(s, importedFromMs, importedToMs),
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
  }) async =>
      _rows
          .where(
            (s) =>
                s.lifecycleStatus == LifecycleStatus.ready &&
                (categoryId == null || s.categoryId == categoryId) &&
                (!favoritesOnly || s.isFavorite) &&
                _linkedToTag(s.id, tagId) &&
                _inDateRange(s, importedFromMs, importedToMs),
          )
          .length;

  @override
  Future<List<Screenshot>> searchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  }) async {
    final List<Screenshot> list = _rows
        .where(
          (s) =>
              s.lifecycleStatus == LifecycleStatus.ready &&
              (categoryId == null || s.categoryId == categoryId) &&
              (!favoritesOnly || s.isFavorite) &&
              _linkedToTag(s.id, tagId) &&
              _inDateRange(s, importedFromMs, importedToMs) &&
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
  }) async => _rows
      .where(
        (s) =>
            s.lifecycleStatus == LifecycleStatus.ready &&
            (categoryId == null || s.categoryId == categoryId) &&
            (!favoritesOnly || s.isFavorite) &&
            _linkedToTag(s.id, tagId) &&
            _inDateRange(s, importedFromMs, importedToMs) &&
            (s.searchText.contains(normalizedQuery) ||
                s.searchFilename.contains(normalizedQuery) ||
                s.searchDisplayName.contains(normalizedQuery) ||
                s.searchNote.contains(normalizedQuery) ||
                _hasTagMatch(s, normalizedQuery)),
      )
      .length;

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
