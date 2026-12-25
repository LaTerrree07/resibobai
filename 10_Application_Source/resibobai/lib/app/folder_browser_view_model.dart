import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../core/utils/folder_rules.dart';
import '../data/models/app_enums.dart';
import '../data/models/folder_models.dart';
import '../data/models/screenshot.dart';
import '../data/repositories/screenshot_repository.dart';

/// Library folders view state: root folder list, nested folder navigation,
/// Unfiled screenshots, direct screenshots of the open folder and counts.
/// Folder changes only update SQLite metadata; image files never move.
class FolderBrowserViewModel extends ChangeNotifier {
  FolderBrowserViewModel({required this.repository}) {
    repository.addListener(_onRepositoryChanged);
    unawaited(refresh());
  }

  final ScreenshotRepository repository;

  static const int pageSize = 30;

  int? _currentFolderId;
  bool _showingUnfiled = false;
  List<Folder> _path = const <Folder>[];
  List<Folder> _folders = const <Folder>[];
  Map<int, FolderCounts> _counts = const <int, FolderCounts>{};
  FolderCounts? _currentCounts;
  List<Screenshot> _screenshots = const <Screenshot>[];
  int _screenshotTotal = 0;
  int _unfiledCount = 0;
  int _allFolderCount = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  bool _disposed = false;
  int _generation = 0;

  int? get currentFolderId => _currentFolderId;
  bool get showingUnfiled => _showingUnfiled;
  List<Folder> get path => _path;
  List<Folder> get folders => _folders;
  FolderCounts? get currentCounts => _currentCounts;
  List<Screenshot> get screenshots => _screenshots;
  int get screenshotTotal => _screenshotTotal;
  int get unfiledCount => _unfiledCount;
  int get allFolderCount => _allFolderCount;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  bool get hasMoreScreenshots => _screenshots.length < _screenshotTotal;

  /// True at root (no folder open and not showing Unfiled).
  bool get atRoot => _currentFolderId == null && !_showingUnfiled;

  /// Back-button target exists inside a folder or in the Unfiled view.
  bool get canGoBack =>
      _showingUnfiled || (_currentFolderId != null && _path.isNotEmpty);

  /// True when a new child folder can be created at the current location.
  bool get canCreateSubfolder =>
      !_showingUnfiled && _path.length < maxFolderDepth;

  FolderCounts? countsFor(int folderId) => _counts[folderId];

  void _onRepositoryChanged() {
    if (_disposed) return;
    unawaited(refresh(keepLoaded: true));
  }

  Future<void> openRoot() async {
    _currentFolderId = null;
    _showingUnfiled = false;
    await refresh();
  }

  Future<void> openUnfiled() async {
    _currentFolderId = null;
    _showingUnfiled = true;
    await refresh();
  }

  Future<void> openFolder(int folderId) async {
    _currentFolderId = folderId;
    _showingUnfiled = false;
    await refresh();
  }

  /// Android back navigation inside the Folders view.
  Future<void> goUp() async {
    if (_showingUnfiled) {
      await openRoot();
      return;
    }
    final List<Folder> path = _path;
    if (path.length > 1) {
      await openFolder(path[path.length - 2].id);
      return;
    }
    await openRoot();
  }

  Future<void> refresh({bool keepLoaded = false}) async {
    final int generation = ++_generation;
    if (!keepLoaded) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      // Recover safely if the open folder no longer exists.
      if (_currentFolderId != null) {
        final List<Folder> resolved = await repository.folderPath(
          _currentFolderId!,
        );
        if (resolved.isEmpty) {
          _currentFolderId = null;
          _showingUnfiled = false;
        } else {
          _path = resolved;
          _currentFolderId = resolved.last.id;
        }
      } else {
        _path = const <Folder>[];
      }
      final List<Folder> allFolders = await repository.allFolders();
      final int unfiled = await repository.unfiledCount();
      List<Folder> children = const <Folder>[];
      final Map<int, FolderCounts> counts = <int, FolderCounts>{};
      FolderCounts? currentCounts;
      List<Screenshot> screenshots = const <Screenshot>[];
      int screenshotTotal = 0;
      final LibrarySortOrder sort = LibrarySortOrder.newestFirst;
      final int limit = keepLoaded && _screenshots.length > pageSize
          ? _screenshots.length
          : pageSize;
      if (_currentFolderId != null) {
        children = await repository.childFolders(_currentFolderId);
        for (final Folder child in children) {
          counts[child.id] = await repository.folderCounts(child.id);
        }
        currentCounts = await repository.folderCounts(_currentFolderId!);
        screenshots = await repository.readyScreenshots(
          folderId: _currentFolderId,
          sort: sort,
          limit: limit,
          offset: 0,
        );
        screenshotTotal = currentCounts.directScreenshots;
      } else if (_showingUnfiled) {
        screenshots = await repository.readyScreenshots(
          unfiledOnly: true,
          sort: sort,
          limit: limit,
          offset: 0,
        );
        screenshotTotal = unfiled;
      } else {
        children = await repository.childFolders(null);
        for (final Folder child in children) {
          counts[child.id] = await repository.folderCounts(child.id);
        }
      }
      if (_disposed || generation != _generation) return;
      _folders = children;
      _counts = counts;
      _currentCounts = currentCounts;
      _screenshots = screenshots;
      _screenshotTotal = screenshotTotal;
      _unfiledCount = unfiled;
      _allFolderCount = allFolders.length;
      _loading = false;
      _error = null;
      notifyListeners();
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _loading = false;
      _error = 'Something went wrong.';
      notifyListeners();
    }
  }

  Future<void> loadMoreScreenshots() async {
    if (_loading || _loadingMore || !hasMoreScreenshots) return;
    _loadingMore = true;
    notifyListeners();
    try {
      final int generation = _generation;
      final List<Screenshot> next = _showingUnfiled
          ? await repository.readyScreenshots(
              unfiledOnly: true,
              sort: LibrarySortOrder.newestFirst,
              limit: pageSize,
              offset: _screenshots.length,
            )
          : await repository.readyScreenshots(
              folderId: _currentFolderId,
              sort: LibrarySortOrder.newestFirst,
              limit: pageSize,
              offset: _screenshots.length,
            );
      if (_disposed || generation != _generation) return;
      _screenshots = <Screenshot>[..._screenshots, ...next];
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
    repository.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
