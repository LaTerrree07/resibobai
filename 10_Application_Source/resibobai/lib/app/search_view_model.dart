import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../core/utils/text_normalizer.dart';
import '../data/models/app_enums.dart';
import '../data/models/folder_models.dart';
import '../data/models/import_date_filter.dart';
import '../data/models/recent_search.dart';
import '../data/models/screenshot.dart';
import '../data/models/settings_models.dart';
import '../data/repositories/screenshot_repository.dart';
import '../data/repositories/search_history_repository.dart';
import 'settings_controller.dart';

/// Search state: debounced literal search on normalized OCR text and filename,
/// category, folder scope (optionally including descendant folders),
/// favorite and imported-date filters, persisted sort order, 30-record pages
/// and stale-result protection through a generation token. The query is kept
/// while the tab stays alive in the app shell.
class SearchViewModel extends ChangeNotifier {
  SearchViewModel({
    required this.repository,
    required this.settings,
    this.searchHistory,
    this.debounce = const Duration(milliseconds: 300),
  }) : _historyEnabledAtLoad = settings.searchHistoryEnabled {
    repository.addListener(_onRepositoryChanged);
    settings.addListener(_onSettingsChanged);
    unawaited(_refreshPendingOnly());
    unawaited(_refreshRecents());
  }

  final ScreenshotRepository repository;
  final SettingsController settings;
  final SearchHistoryRepository? searchHistory;
  final Duration debounce;

  List<RecentSearch> _recents = const <RecentSearch>[];
  bool _historyEnabledAtLoad;

  static const int pageSize = 30;

  String _query = '';
  int? _selectedCategoryId;
  int? _folderFilterId;
  bool _unfiledOnly = false;
  bool _includeDescendantFolders = false;
  List<Folder> _folders = const <Folder>[];
  bool _favoritesOnly = false;
  ImportDateFilter _dateFilter = const ImportDateFilter.allTime();
  final List<Category> _categories = Category.seeds;
  List<Screenshot> _results = const <Screenshot>[];
  int _total = 0;
  int _pendingOcr = 0;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  bool _disposed = false;
  int _generation = 0;
  Timer? _timer;
  LibrarySortOrder? _sortOrderAtLoad;

  String get query => _query;
  String get normalizedQuery => normalizeText(_query);
  bool get hasQuery => normalizedQuery.isNotEmpty;
  bool get favoritesOnly => _favoritesOnly;

  /// True when any filter chip is active, even without a query.
  bool get hasActiveFilters =>
      _favoritesOnly ||
      _selectedCategoryId != null ||
      _folderFilterId != null ||
      _unfiledOnly ||
      _dateFilter.isActive;
  ImportDateFilter get dateFilter => _dateFilter;

  /// Folder scope filter. Default null searches all folders.
  int? get folderFilterId => _folderFilterId;
  bool get unfiledOnly => _unfiledOnly;
  bool get includeDescendantFolders =>
      _folderFilterId != null && _includeDescendantFolders;
  List<Folder> get folders => _folders;

  /// Display path ("Parent > Child") for [folderId], or null for Unfiled or
  /// an unknown folder.
  String? folderPathFor(int? folderId) {
    if (folderId == null) return null;
    final List<Folder> path = <Folder>[];
    final Set<int> seen = <int>{};
    int? current = folderId;
    while (current != null) {
      if (!seen.add(current)) break;
      Folder? match;
      for (final Folder f in _folders) {
        if (f.id == current) {
          match = f;
          break;
        }
      }
      if (match == null) break;
      path.insert(0, match);
      current = match.parentId;
    }
    if (path.isEmpty) return null;
    return path.map((Folder f) => f.name).join(' > ');
  }

  String? get selectedFolderPath => folderPathFor(_folderFilterId);

  /// True when the screen should show results (query or active filters).
  bool get showsResults => hasQuery || hasActiveFilters;
  int? get selectedCategoryId => _selectedCategoryId;
  List<Category> get categories => _categories;
  List<Screenshot> get results => _results;
  int get total => _total;
  int get pendingOcr => _pendingOcr;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  bool get hasMore => _results.length < _total;
  LibrarySortOrder get sortOrder => settings.librarySortOrder;
  List<RecentSearch> get recentSearches => _recents;
  bool get searchHistoryEnabled => settings.searchHistoryEnabled;

  /// Submits a completed search: runs the search and, when local history is
  /// enabled, records it. Typing alone never records history.
  Future<void> submitQuery(String raw) async {
    setQuery(raw);
    if (!settings.searchHistoryEnabled) return;
    final String key = normalizedQuery;
    if (key.isEmpty || searchHistory == null) return;
    try {
      await searchHistory!.recordSearch(
        displayQuery: raw.trim(),
        queryKey: key,
        usedAt: DateTime.now().toUtc(),
      );
      await _refreshRecents();
    } catch (_) {
      // Recording history must never break searching.
    }
  }

  Future<void> removeRecentSearch(int id) async {
    try {
      await searchHistory?.removeRecentSearch(id);
      await _refreshRecents();
    } catch (_) {
      // Non-blocking.
    }
  }

  Future<void> clearRecentSearches() async {
    try {
      await searchHistory?.clearRecentSearches();
      _recents = const <RecentSearch>[];
      if (!_disposed) notifyListeners();
    } catch (_) {
      // Non-blocking.
    }
  }

  Future<void> _refreshRecents() async {
    if (_disposed) return;
    _historyEnabledAtLoad = settings.searchHistoryEnabled;
    if (!settings.searchHistoryEnabled || searchHistory == null) {
      if (_recents.isNotEmpty) {
        _recents = const <RecentSearch>[];
        if (!_disposed) notifyListeners();
      }
      return;
    }
    try {
      final List<RecentSearch> rows = await searchHistory!.recentSearches();
      if (_disposed || !settings.searchHistoryEnabled) return;
      _recents = rows;
      notifyListeners();
    } catch (_) {
      // Non-blocking: search stays usable.
    }
  }

  void _onRepositoryChanged() {
    if (_disposed) return;
    if (!showsResults) {
      unawaited(_refreshPendingOnly());
      return;
    }
    _scheduleSearch(immediate: true);
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    if (_historyEnabledAtLoad != settings.searchHistoryEnabled) {
      _historyEnabledAtLoad = settings.searchHistoryEnabled;
      if (!settings.searchHistoryEnabled) {
        _recents = const <RecentSearch>[];
      } else {
        unawaited(_refreshRecents());
      }
    }
    if (_sortOrderAtLoad != settings.librarySortOrder && showsResults) {
      _scheduleSearch(immediate: true);
    } else {
      notifyListeners();
    }
  }

  /// Updates the query text and debounces the search.
  void setQuery(String raw) {
    if (_query == raw) return;
    _query = raw;
    notifyListeners();
    if (normalizedQuery.isEmpty) {
      _timer?.cancel();
      _generation++;
      _results = const <Screenshot>[];
      _total = 0;
      _error = null;
      _loading = false;
      _loadingMore = false;
      if (hasActiveFilters) {
        unawaited(_search());
      } else {
        notifyListeners();
      }
      return;
    }
    _scheduleSearch(immediate: false);
  }

  void clearQuery() => setQuery('');

  Future<void> selectCategory(int? categoryId) async {
    if (_selectedCategoryId == categoryId) return;
    _selectedCategoryId = categoryId;
    notifyListeners();
    await _afterFilterChange();
  }

  Future<void> selectFavoritesOnly(bool value) async {
    if (_favoritesOnly == value) return;
    _favoritesOnly = value;
    notifyListeners();
    await _afterFilterChange();
  }

  /// Selects a folder scope. Null searches all folders. Choosing all folders
  /// turns off the include-subfolders option.
  Future<void> selectFolder(int? folderId) async {
    if (_folderFilterId == folderId && !_unfiledOnly) return;
    _folderFilterId = folderId;
    _unfiledOnly = false;
    if (folderId == null) _includeDescendantFolders = false;
    notifyListeners();
    await _afterFilterChange();
  }

  /// Applies all filters from the shared filter sheet in one refresh. Invalid
  /// custom date ranges leave every filter unchanged.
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
    _selectedCategoryId = categoryId;
    _folderFilterId = nextFolder;
    _unfiledOnly = nextUnfiled;
    _includeDescendantFolders = nextInclude;
    _favoritesOnly = favoritesOnly;
    _dateFilter = dateFilter;
    notifyListeners();
    await _afterFilterChange();
  }

  /// Controls whether the folder scope also includes descendant folders.
  /// Ignored when no folder is selected.
  Future<void> setIncludeDescendants(bool value) async {
    if (_folderFilterId == null || _includeDescendantFolders == value) return;
    _includeDescendantFolders = value;
    notifyListeners();
    await _afterFilterChange();
  }

  /// Applies an imported-date filter. Invalid custom ranges are ignored and
  /// the previous filter stays active. Returns true when applied.
  Future<bool> selectDateFilter(ImportDateFilter filter) async {
    if (!filter.isValid) return false;
    if (_dateFilter == filter) return true;
    _dateFilter = filter;
    notifyListeners();
    await _afterFilterChange();
    return true;
  }

  Future<void> clearDateFilter() async {
    await selectDateFilter(const ImportDateFilter.allTime());
  }

  /// Resets category, favorites, folder and date filters at once. The query
  /// text stays unchanged.
  Future<void> clearAllFilters() async {
    if (!(_favoritesOnly ||
        _selectedCategoryId != null ||
        _folderFilterId != null ||
        _unfiledOnly ||
        _dateFilter.isActive)) {
      return;
    }
    _selectedCategoryId = null;
    _favoritesOnly = false;
    _folderFilterId = null;
    _unfiledOnly = false;
    _includeDescendantFolders = false;
    _dateFilter = const ImportDateFilter.allTime();
    notifyListeners();
    await _afterFilterChange();
  }

  Future<void> _afterFilterChange() async {
    if (showsResults) {
      _scheduleSearch(immediate: true);
    } else {
      _timer?.cancel();
      _generation++;
      _results = const <Screenshot>[];
      _total = 0;
      _error = null;
      _loading = false;
      _loadingMore = false;
      notifyListeners();
      unawaited(_refreshPendingOnly());
    }
  }

  Future<void> setSortOrder(LibrarySortOrder order) async {
    if (settings.librarySortOrder == order) return;
    await settings.setLibrarySortOrder(order);
  }

  /// Retries the current query after an error.
  void retry() {
    if (showsResults) _scheduleSearch(immediate: true);
  }

  void _scheduleSearch({required bool immediate}) {
    _timer?.cancel();
    if (immediate || debounce == Duration.zero) {
      unawaited(_search());
      return;
    }
    _timer = Timer(debounce, () {
      if (!_disposed) unawaited(_search());
    });
  }

  /// Drops a folder scope whose folder no longer exists.
  void _applyFolders(List<Folder> folders) {
    _folders = folders;
    if (_folderFilterId != null &&
        !folders.any((Folder f) => f.id == _folderFilterId)) {
      _folderFilterId = null;
    }
    if (_folderFilterId == null) _includeDescendantFolders = false;
  }

  static List<Screenshot> _uniqueById(List<Screenshot> rows) {
    final Set<int> seen = <int>{};
    return rows.where((Screenshot s) => seen.add(s.id)).toList(growable: false);
  }

  Future<void> _refreshPendingOnly() async {
    try {
      final List<Folder> folders = await repository.allFolders();
      final OcrStatusCounts counts = await repository.ocrStatusCounts();
      if (_disposed) return;
      _applyFolders(folders);
      if (_selectedCategoryId != null &&
          !_categories.any((Category c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = null;
      }
      _pendingOcr = counts.waiting;
      notifyListeners();
    } catch (_) {
      // Non-blocking: empty-query guidance stays usable.
    }
  }

  Future<void> _search() async {
    final String normalized = normalizedQuery;
    final bool queryMode = normalized.isNotEmpty;
    if (!queryMode && !hasActiveFilters) return;
    final int generation = ++_generation;
    _loading = true;
    _error = null;
    _loadingMore = false;
    notifyListeners();
    try {
      final List<Folder> folders = await repository.allFolders();
      if (_selectedCategoryId != null &&
          !_categories.any((Category c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = null;
      }
      _applyFolders(folders);
      if (!queryMode && !hasActiveFilters) {
        if (_disposed || generation != _generation) return;
        _results = const <Screenshot>[];
        _total = 0;
        _loading = false;
        _error = null;
        notifyListeners();
        return;
      }
      final LibrarySortOrder sort = settings.librarySortOrder;
      final ImportDateBounds bounds = _dateFilter.resolveBounds();
      final int? folderScope = _folderFilterId;
      final bool descendants = includeDescendantFolders;
      final List<Screenshot> rows = queryMode
          ? await repository.searchReady(
              normalizedQuery: normalized,
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              importedFromMs: bounds.fromMs,
              importedToMs: bounds.toMs,
              folderId: folderScope,
              unfiledOnly: _unfiledOnly,
              includeDescendantFolders: descendants,
              sort: sort,
              limit: pageSize,
              offset: 0,
            )
          : await repository.readyScreenshots(
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              importedFromMs: bounds.fromMs,
              importedToMs: bounds.toMs,
              folderId: folderScope,
              unfiledOnly: _unfiledOnly,
              includeDescendantFolders: descendants,
              sort: sort,
              limit: pageSize,
              offset: 0,
            );
      final int total = queryMode
          ? await repository.countSearchReady(
              normalizedQuery: normalized,
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              importedFromMs: bounds.fromMs,
              importedToMs: bounds.toMs,
              folderId: folderScope,
              unfiledOnly: _unfiledOnly,
              includeDescendantFolders: descendants,
            )
          : await repository.countReady(
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              importedFromMs: bounds.fromMs,
              importedToMs: bounds.toMs,
              folderId: folderScope,
              unfiledOnly: _unfiledOnly,
              includeDescendantFolders: descendants,
            );
      final OcrStatusCounts counts = await repository.ocrStatusCounts();
      if (_disposed || generation != _generation) return;
      _results = _uniqueById(rows);
      _total = total;
      _pendingOcr = counts.waiting;
      _loading = false;
      _error = null;
      _sortOrderAtLoad = sort;
      notifyListeners();
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _loading = false;
      _error = 'Something went wrong.';
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !hasMore || !showsResults) return;
    final String normalized = normalizedQuery;
    final int generation = _generation;
    _loadingMore = true;
    notifyListeners();
    try {
      final ImportDateBounds bounds = _dateFilter.resolveBounds();
      final int? folderScope = _folderFilterId;
      final bool descendants = includeDescendantFolders;
      final List<Screenshot> next = normalized.isNotEmpty
          ? await repository.searchReady(
              normalizedQuery: normalized,
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              importedFromMs: bounds.fromMs,
              importedToMs: bounds.toMs,
              folderId: folderScope,
              unfiledOnly: _unfiledOnly,
              includeDescendantFolders: descendants,
              sort: settings.librarySortOrder,
              limit: pageSize,
              offset: _results.length,
            )
          : await repository.readyScreenshots(
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              importedFromMs: bounds.fromMs,
              importedToMs: bounds.toMs,
              folderId: folderScope,
              unfiledOnly: _unfiledOnly,
              includeDescendantFolders: descendants,
              sort: settings.librarySortOrder,
              limit: pageSize,
              offset: _results.length,
            );
      if (_disposed || generation != _generation) return;
      final Set<int> existing = _results.map((Screenshot s) => s.id).toSet();
      _results = <Screenshot>[
        ..._results,
        ...next.where((Screenshot s) => existing.add(s.id)),
      ];
      _loadingMore = false;
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      _loadingMore = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    repository.removeListener(_onRepositoryChanged);
    settings.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
