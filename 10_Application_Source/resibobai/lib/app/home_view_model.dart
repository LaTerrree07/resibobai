import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../data/models/app_enums.dart';
import '../data/models/screenshot.dart';
import '../data/models/settings_models.dart';
import '../data/repositories/screenshot_repository.dart';

/// Home state: real archive/OCR counts, recent ready records and category
/// counts. Refreshes when the repository reports committed changes.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this.repository) {
    repository.addListener(_onRepositoryChanged);
    unawaited(refresh());
  }

  final ScreenshotRepository repository;

  static const int recentLimit = 6;

  OcrStatusCounts _counts = OcrStatusCounts.empty;
  List<Screenshot> _recent = const <Screenshot>[];
  List<CategoryCount> _categoryCounts = const <CategoryCount>[];
  List<Category> _categories = Category.seeds;
  int _favoritesCount = 0;
  bool _loading = true;
  bool _disposed = false;

  OcrStatusCounts get counts => _counts;
  List<Screenshot> get recent => _recent;
  List<CategoryCount> get categoryCounts => _categoryCounts;
  List<Category> get categories => _categories;
  int get favoritesCount => _favoritesCount;
  bool get loading => _loading;

  int countForCategory(int categoryId) {
    for (final CategoryCount c in _categoryCounts) {
      if (c.categoryId == categoryId) return c.count;
    }
    return 0;
  }

  void _onRepositoryChanged() {
    unawaited(refresh());
  }

  Future<void> refresh() async {
    try {
      final OcrStatusCounts counts = await repository.ocrStatusCounts();
      final List<Screenshot> recent = await repository.readyScreenshots(
        sort: LibrarySortOrder.newestFirst,
        limit: recentLimit,
        offset: 0,
      );
      final List<CategoryCount> categoryCounts =
          await repository.categoryCounts();
      final List<Category> categories = await repository.categories();
      final int favoritesCount = await repository.countReady(
        favoritesOnly: true,
      );
      if (_disposed) return;
      _counts = counts;
      _recent = recent;
      _categoryCounts = categoryCounts;
      _categories = categories;
      _favoritesCount = favoritesCount;
      _loading = false;
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      _loading = false;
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
