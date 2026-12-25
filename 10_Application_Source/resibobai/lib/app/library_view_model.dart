import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../data/models/app_enums.dart';
import '../data/models/screenshot.dart';
import '../data/models/settings_models.dart';
import '../data/models/tag.dart';
import '../data/repositories/screenshot_repository.dart';
import 'settings_controller.dart';

/// Library state with real ready records, category filter (including Others),
/// date sorting, grid/list mode and 30-record paging.
class LibraryViewModel extends ChangeNotifier {
  LibraryViewModel({required this.repository, required this.settings}) {
    repository.addListener(_onRepositoryChanged);
    settings.addListener(_onSettingsChanged);
    unawaited(refresh());
  }

  final ScreenshotRepository repository;
  final SettingsController settings;

  static const int pageSize = 30;

  List<Screenshot> _items = const <Screenshot>[];
  List<Category> _categories = Category.seeds;
  List<CategoryCount> _categoryCounts = const <CategoryCount>[];
  int _allTotal = 0;
  int _total = 0;
  int? _selectedCategoryId;
  int? _selectedTagId;
  List<Tag> _tags = const <Tag>[];
  bool _favoritesOnly = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  bool _disposed = false;
  int _loadGeneration = 0;

  List<Screenshot> get items => _items;
  List<Category> get categories => _categories;
  List<CategoryCount> get categoryCounts => _categoryCounts;
  int get allTotal => _allTotal;
  int get total => _total;

  int countForCategory(int categoryId) {
    for (final CategoryCount c in _categoryCounts) {
      if (c.categoryId == categoryId) return c.count;
    }
    return 0;
  }
  int? get selectedCategoryId => _selectedCategoryId;
  int? get selectedTagId => _selectedTagId;
  List<Tag> get tags => _tags;
  bool get favoritesOnly => _favoritesOnly;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  bool get hasMore => _items.length < _total;
  LibraryViewMode get viewMode => settings.libraryViewMode;
  LibrarySortOrder get sortOrder => settings.librarySortOrder;

  void _onRepositoryChanged() {
    unawaited(refresh(keepLoaded: true));
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    // Sorting is server-side; reload when sort order changes. View mode is a
    // pure presentation change and only needs a rebuild.
    if (_sortOrderAtLoad != settings.librarySortOrder) {
      unawaited(refresh());
    } else {
      notifyListeners();
    }
  }

  LibrarySortOrder? _sortOrderAtLoad;

  Future<void> refresh({bool keepLoaded = false}) async {
    final int generation = ++_loadGeneration;
    if (!keepLoaded) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final List<Category> categories = await repository.categories();
      if (_selectedCategoryId != null &&
          !categories.any((Category c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = null;
      }
      final List<Tag> tags = await repository.tags();
      if (_selectedTagId != null &&
          !tags.any((Tag t) => t.id == _selectedTagId)) {
        _selectedTagId = null;
      }
      final int limit = keepLoaded
          ? (_items.isEmpty ? pageSize : _items.length)
          : pageSize;
      final List<Screenshot> list = await repository.readyScreenshots(
        categoryId: _selectedCategoryId,
        favoritesOnly: _favoritesOnly,
        tagId: _selectedTagId,
        sort: settings.librarySortOrder,
        limit: limit < pageSize ? pageSize : limit,
        offset: 0,
      );
      final int count = await repository.countReady(
        categoryId: _selectedCategoryId,
        favoritesOnly: _favoritesOnly,
        tagId: _selectedTagId,
      );
      final int allTotal = await repository.countReady();
      final List<CategoryCount> categoryCounts =
          await repository.categoryCounts();
      if (_disposed || generation != _loadGeneration) return;
      _categories = categories;
      _tags = tags;
      _categoryCounts = categoryCounts;
      _allTotal = allTotal;
      _items = list;
      _total = count;
      _loading = false;
      _error = null;
      _sortOrderAtLoad = settings.librarySortOrder;
      notifyListeners();
    } catch (_) {
      if (_disposed || generation != _loadGeneration) return;
      _loading = false;
      _error = 'Something went wrong.';
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !hasMore) return;
    _loadingMore = true;
    notifyListeners();
    try {
      final int generation = _loadGeneration;
      final List<Screenshot> next = await repository.readyScreenshots(
        categoryId: _selectedCategoryId,
        favoritesOnly: _favoritesOnly,
        tagId: _selectedTagId,
        sort: settings.librarySortOrder,
        limit: pageSize,
        offset: _items.length,
      );
      if (_disposed || generation != _loadGeneration) return;
      _items = <Screenshot>[..._items, ...next];
      _loadingMore = false;
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectCategory(int? categoryId) async {
    if (_selectedCategoryId == categoryId) return;
    _selectedCategoryId = categoryId;
    await refresh();
  }

  Future<void> selectFavoritesOnly(bool value) async {
    if (_favoritesOnly == value) return;
    _favoritesOnly = value;
    await refresh();
  }

  Future<void> selectTag(int? tagId) async {
    if (_selectedTagId == tagId) return;
    _selectedTagId = tagId;
    await refresh();
  }

  /// Sets or clears the favorite flag. Returns false on failure.
  Future<bool> setFavorite(Screenshot item, bool favorite) async {
    try {
      await repository.setFavorite(
        item.id,
        favorite,
        updatedAt: DateTime.now().toUtc(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setSortOrder(LibrarySortOrder order) async {
    if (settings.librarySortOrder == order) return;
    await settings.setLibrarySortOrder(order);
  }

  Future<void> toggleViewMode() async {
    await settings.setLibraryViewMode(
      viewMode == LibraryViewMode.grid
          ? LibraryViewMode.list
          : LibraryViewMode.grid,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    repository.removeListener(_onRepositoryChanged);
    settings.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
