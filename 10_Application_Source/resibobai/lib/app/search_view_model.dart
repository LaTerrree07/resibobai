import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../core/utils/text_normalizer.dart';
import '../data/models/app_enums.dart';
import '../data/models/screenshot.dart';
import '../data/models/settings_models.dart';
import '../data/models/tag.dart';
import '../data/repositories/screenshot_repository.dart';
import 'settings_controller.dart';

/// Search state: debounced literal search on normalized OCR text and filename,
/// category filter, persisted sort order, 30-record pages and stale-result
/// protection through a generation token. The query is kept while the tab
/// stays alive in the app shell.
class SearchViewModel extends ChangeNotifier {
  SearchViewModel({
    required this.repository,
    required this.settings,
    this.debounce = const Duration(milliseconds: 300),
  }) {
    repository.addListener(_onRepositoryChanged);
    settings.addListener(_onSettingsChanged);
    unawaited(_refreshPendingOnly());
  }

  final ScreenshotRepository repository;
  final SettingsController settings;
  final Duration debounce;

  static const int pageSize = 30;

  String _query = '';
  int? _selectedCategoryId;
  int? _selectedTagId;
  List<Tag> _tags = const <Tag>[];
  bool _favoritesOnly = false;
  List<Category> _categories = Category.seeds;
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
      _favoritesOnly || _selectedCategoryId != null || _selectedTagId != null;

  int? get selectedTagId => _selectedTagId;
  List<Tag> get tags => _tags;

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

  Future<void> selectTag(int? tagId) async {
    if (_selectedTagId == tagId) return;
    _selectedTagId = tagId;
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

  Future<void> _refreshPendingOnly() async {
    try {
      final List<Category> categories = await repository.categories();
      final List<Tag> tags = await repository.tags();
      final OcrStatusCounts counts = await repository.ocrStatusCounts();
      if (_disposed) return;
      _categories = categories;
      _tags = tags;
      if (_selectedCategoryId != null &&
          !categories.any((Category c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = null;
      }
      if (_selectedTagId != null &&
          !tags.any((Tag t) => t.id == _selectedTagId)) {
        _selectedTagId = null;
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
      final List<Category> categories = await repository.categories();
      final List<Tag> tags = await repository.tags();
      if (_selectedCategoryId != null &&
          !categories.any((Category c) => c.id == _selectedCategoryId)) {
        _selectedCategoryId = null;
      }
      if (_selectedTagId != null &&
          !tags.any((Tag t) => t.id == _selectedTagId)) {
        _selectedTagId = null;
      }
      final LibrarySortOrder sort = settings.librarySortOrder;
      final List<Screenshot> rows = queryMode
          ? await repository.searchReady(
              normalizedQuery: normalized,
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              tagId: _selectedTagId,
              sort: sort,
              limit: pageSize,
              offset: 0,
            )
          : await repository.readyScreenshots(
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              tagId: _selectedTagId,
              sort: sort,
              limit: pageSize,
              offset: 0,
            );
      final int total = queryMode
          ? await repository.countSearchReady(
              normalizedQuery: normalized,
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              tagId: _selectedTagId,
            )
          : await repository.countReady(
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              tagId: _selectedTagId,
            );
      final OcrStatusCounts counts = await repository.ocrStatusCounts();
      if (_disposed || generation != _generation) return;
      _categories = categories;
      _tags = tags;
      _results = rows;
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
      final List<Screenshot> next = normalized.isNotEmpty
          ? await repository.searchReady(
              normalizedQuery: normalized,
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              tagId: _selectedTagId,
              sort: settings.librarySortOrder,
              limit: pageSize,
              offset: _results.length,
            )
          : await repository.readyScreenshots(
              categoryId: _selectedCategoryId,
              favoritesOnly: _favoritesOnly,
              tagId: _selectedTagId,
              sort: settings.librarySortOrder,
              limit: pageSize,
              offset: _results.length,
            );
      if (_disposed || generation != _generation) return;
      _results = <Screenshot>[..._results, ...next];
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
