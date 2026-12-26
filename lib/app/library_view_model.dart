import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../data/models/app_enums.dart';
import '../data/models/folder_models.dart';
import '../data/models/import_date_filter.dart';
import '../data/models/screenshot.dart';
import '../data/models/settings_models.dart';
import '../core/constants/app_strings.dart';
import '../data/repositories/screenshot_repository.dart';
import 'settings_controller.dart';

/// Primary Library views. Exactly two: Screenshots and Folders.
enum LibrarySection { screenshots, folders }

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
  final List<Category> _categories = Category.seeds;
  List<CategoryCount> _categoryCounts = const <CategoryCount>[];
  List<Folder> _folders = const <Folder>[];
  int _allTotal = 0;
  int _total = 0;
  int? _selectedCategoryId;
  int? _folderFilterId;
  bool _unfiledOnly = false;
  bool _includeDescendantFolders = false;
  LibrarySection _section = LibrarySection.screenshots;
  bool _favoritesOnly = false;
  ImportDateFilter _dateFilter = const ImportDateFilter.allTime();
  bool _selectionMode = false;
  final Set<int> _selectedIds = <int>{};
  bool _selectionClearedNotice = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  bool _disposed = false;
  int _loadGeneration = 0;

  List<Screenshot> get items => _items;
  List<Category> get categories => _categories;
  List<Folder> get folders => _folders;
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
  int? get folderFilterId => _folderFilterId;
  bool get unfiledOnly => _unfiledOnly;
  bool get includeDescendantFolders =>
      _folderFilterId != null && _includeDescendantFolders;
  LibrarySection get section => _section;
  bool get favoritesOnly => _favoritesOnly;

  /// Switches between Screenshots and Folders. Leaving Screenshots exits any
  /// active selection mode.
  void selectSection(LibrarySection section) {
    if (_section == section) return;
    if (section == LibrarySection.folders && _selectionMode) {
      _selectionMode = false;
      _selectedIds.clear();
    }
    _section = section;
    notifyListeners();
  }

  /// Always returns to the Screenshots view.
  void showScreenshots() => selectSection(LibrarySection.screenshots);
  ImportDateFilter get dateFilter => _dateFilter;

  /// True when any filter narrows the ready list.
  bool get hasActiveFilters =>
      _favoritesOnly ||
      _selectedCategoryId != null ||
      _folderFilterId != null ||
      _unfiledOnly ||
      _dateFilter.isActive;

  /// Lightweight plain-text summary of active filters, such as
  /// "Receipts · Favorites". Returns an empty string when none are active.
  String get activeFilterSummary {
    final List<String> parts = <String>[];
    if (_selectedCategoryId != null) {
      final Category category = _categories.firstWhere(
        (Category c) => c.id == _selectedCategoryId,
        orElse: () => Category.seeds.last,
      );
      parts.add(category.name);
    }
    if (_unfiledOnly) {
      parts.add(AppStrings.unfiled);
    } else if (_folderFilterId != null) {
      final Folder folder = _folders.firstWhere(
        (Folder f) => f.id == _folderFilterId,
        orElse: () => Folder(
          id: _folderFilterId!,
          name: 'Folder',
          parentId: null,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      parts.add(folder.name);
    }
    if (_dateFilter.isActive) {
      parts.add(_dateFilter.label());
    }
    if (_favoritesOnly) {
      parts.add(AppStrings.favorites);
    }
    return parts.join(' · ');
  }
  bool get loading => _loading;
  bool get selectionMode => _selectionMode;
  int get selectedCount => _selectedIds.length;
  bool isSelected(int id) => _selectedIds.contains(id);
  List<int> get selectedIds => _selectedIds.toList(growable: false);

  static const int maxSelection = 50;

  bool enterSelection(int id) {
    if (_selectedIds.length >= maxSelection && !_selectedIds.contains(id)) {
      return false;
    }
    _selectionMode = true;
    _selectedIds.add(id);
    notifyListeners();
    return true;
  }

  /// Toggles one record. Returns false when the 50-item limit would be
  /// exceeded (the selection is unchanged).
  bool toggleSelection(int id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
      notifyListeners();
      return true;
    }
    if (_selectedIds.length >= maxSelection) return false;
    _selectionMode = true;
    _selectedIds.add(id);
    notifyListeners();
    return true;
  }

  /// Adds all currently loaded items up to the selection limit. Returns the
  /// number of items added.
  int selectAllLoaded() {
    int added = 0;
    for (final Screenshot item in _items) {
      if (_selectedIds.length >= maxSelection) break;
      if (_selectedIds.add(item.id)) added++;
    }
    if (added > 0) _selectionMode = true;
    notifyListeners();
    return added;
  }

  void clearSelection() {
    _selectedIds.clear();
    notifyListeners();
  }

  void exitSelection() {
    _selectionMode = false;
    _selectedIds.clear();
    notifyListeners();
  }

  /// Keeps selection mode for the given IDs (for example failed items after a
  /// partial batch operation). Exits when the list is empty.
  void setSelectedIds(List<int> ids) {
    _selectedIds
      ..clear()
      ..addAll(ids.take(maxSelection));
    _selectionMode = _selectedIds.isNotEmpty;
    notifyListeners();
  }

  bool consumeSelectionClearedNotice() {
    final bool value = _selectionClearedNotice;
    _selectionClearedNotice = false;
    return value;
  }

  void _clearSelectionForFilterChange() {
    if (_selectionMode && _selectedIds.isNotEmpty) {
      _selectionClearedNotice = true;
    }
    _selectionMode = false;
    _selectedIds.clear();
  }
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
      if (_selectionMode && _selectedIds.isNotEmpty) {
        _clearSelectionForFilterChange();
      }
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
      if (_selectedCategoryId != null &&
          !_categories.any((Category c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = null;
      }
      if (_folderFilterId != null) {
        final List<Folder> folders = await repository.allFolders();
        if (!folders.any((Folder f) => f.id == _folderFilterId)) {
          _folderFilterId = null;
          _includeDescendantFolders = false;
        }
      }
      final int limit = keepLoaded
          ? (_items.isEmpty ? pageSize : _items.length)
          : pageSize;
      final List<Folder> allFolders = await repository.allFolders();
      _folders = allFolders;
      final ImportDateBounds bounds = _dateFilter.resolveBounds();
      final List<Screenshot> list = await repository.readyScreenshots(
        categoryId: _selectedCategoryId,
        favoritesOnly: _favoritesOnly,
        importedFromMs: bounds.fromMs,
        importedToMs: bounds.toMs,
        folderId: _folderFilterId,
        unfiledOnly: _unfiledOnly,
        includeDescendantFolders: includeDescendantFolders,
        sort: settings.librarySortOrder,
        limit: limit < pageSize ? pageSize : limit,
        offset: 0,
      );
      final int count = await repository.countReady(
        categoryId: _selectedCategoryId,
        favoritesOnly: _favoritesOnly,
        importedFromMs: bounds.fromMs,
        importedToMs: bounds.toMs,
        folderId: _folderFilterId,
        unfiledOnly: _unfiledOnly,
        includeDescendantFolders: includeDescendantFolders,
      );
      final int allTotal = await repository.countReady();
      final List<CategoryCount> categoryCounts =
          await repository.categoryCounts();
      if (_disposed || generation != _loadGeneration) return;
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
      final ImportDateBounds bounds = _dateFilter.resolveBounds();
      final List<Screenshot> next = await repository.readyScreenshots(
        categoryId: _selectedCategoryId,
        favoritesOnly: _favoritesOnly,
        importedFromMs: bounds.fromMs,
        importedToMs: bounds.toMs,
        folderId: _folderFilterId,
        unfiledOnly: _unfiledOnly,
        includeDescendantFolders: includeDescendantFolders,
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
    _clearSelectionForFilterChange();
    _selectedCategoryId = categoryId;
    await refresh();
  }

  Future<void> selectFavoritesOnly(bool value) async {
    if (_favoritesOnly == value) return;
    _clearSelectionForFilterChange();
    _favoritesOnly = value;
    await refresh();
  }

  /// Applies category, folder scope, favorites and date filters in one
  /// refresh. Invalid custom date ranges leave every filter unchanged.
  Future<void> applyFilters({
    required int? categoryId,
    required int? folderId,
    required bool unfiledOnly,
    required bool includeSubfolders,
    required bool favoritesOnly,
    required ImportDateFilter dateFilter,
  }) async {
    if (!dateFilter.isValid) return;
    final bool nextUnfiled = unfiledOnly && folderId == null;
    final int? nextFolder = nextUnfiled ? null : folderId;
    final bool nextInclude = nextFolder != null && includeSubfolders;
    if (_selectedCategoryId == categoryId &&
        _folderFilterId == nextFolder &&
        _unfiledOnly == nextUnfiled &&
        _includeDescendantFolders == nextInclude &&
        _favoritesOnly == favoritesOnly &&
        _dateFilter == dateFilter) {
      return;
    }
    _clearSelectionForFilterChange();
    _selectedCategoryId = categoryId;
    _folderFilterId = nextFolder;
    _unfiledOnly = nextUnfiled;
    _includeDescendantFolders = nextInclude;
    _favoritesOnly = favoritesOnly;
    _dateFilter = dateFilter;
    await refresh();
  }

  /// Applies an imported-date filter. Invalid custom ranges are ignored and
  /// the previous filter stays active. Returns true when applied.
  Future<bool> selectDateFilter(ImportDateFilter filter) async {
    if (!filter.isValid) return false;
    if (_dateFilter == filter) return true;
    _clearSelectionForFilterChange();
    _dateFilter = filter;
    await refresh();
    return true;
  }

  Future<void> clearDateFilter() async {
    await selectDateFilter(const ImportDateFilter.allTime());
  }

  /// Resets category, folder scope, favorites and date filters at once.
  Future<void> clearAllFilters() async {
    if (!hasActiveFilters) return;
    _clearSelectionForFilterChange();
    _selectedCategoryId = null;
    _folderFilterId = null;
    _unfiledOnly = false;
    _includeDescendantFolders = false;
    _favoritesOnly = false;
    _dateFilter = const ImportDateFilter.allTime();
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
