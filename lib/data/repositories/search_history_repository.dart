import '../models/recent_search.dart';

/// Local, opt-in recent-search storage. Production implementation is SQLite;
/// tests use an in-memory fake. Nothing is sent off the device.
abstract interface class SearchHistoryRepository {
  /// Most recently used entries first, bounded by [limit].
  Future<List<RecentSearch>> recentSearches({int limit = 20});

  /// Inserts or moves a query to the most recent position, deduplicated by
  /// normalized key, and trims the table to the newest [maxEntries] rows.
  Future<void> recordSearch({
    required String displayQuery,
    required String queryKey,
    required DateTime usedAt,
    int maxEntries = 20,
  });

  Future<void> removeRecentSearch(int id);

  Future<void> clearRecentSearches();
}
