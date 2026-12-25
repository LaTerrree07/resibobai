import 'package:resibobai/data/models/recent_search.dart';
import 'package:resibobai/data/repositories/search_history_repository.dart';

/// In-memory mirror of the SQLite recent-search behavior for host tests.
class FakeSearchHistoryRepository implements SearchHistoryRepository {
  final List<RecentSearch> entries = <RecentSearch>[];
  int _nextId = 1;

  @override
  Future<List<RecentSearch>> recentSearches({int limit = 20}) async {
    final List<RecentSearch> sorted = <RecentSearch>[...entries]
      ..sort((RecentSearch a, RecentSearch b) {
        final int byTime = b.lastUsedAt.compareTo(a.lastUsedAt);
        return byTime != 0 ? byTime : b.id.compareTo(a.id);
      });
    return sorted.take(limit).toList(growable: false);
  }

  @override
  Future<void> recordSearch({
    required String displayQuery,
    required String queryKey,
    required DateTime usedAt,
    int maxEntries = 20,
  }) async {
    if (queryKey.isEmpty) return;
    entries.removeWhere((RecentSearch e) => e.queryKey == queryKey);
    entries.add(
      RecentSearch(
        id: _nextId++,
        queryKey: queryKey,
        displayQuery: displayQuery,
        lastUsedAt: usedAt.toUtc(),
      ),
    );
    final List<RecentSearch> sorted = <RecentSearch>[...entries]
      ..sort((RecentSearch a, RecentSearch b) {
        final int byTime = b.lastUsedAt.compareTo(a.lastUsedAt);
        return byTime != 0 ? byTime : b.id.compareTo(a.id);
      });
    final Set<int> keep = sorted.take(maxEntries).map((RecentSearch e) => e.id).toSet();
    entries.removeWhere((RecentSearch e) => !keep.contains(e.id));
  }

  @override
  Future<void> removeRecentSearch(int id) async {
    entries.removeWhere((RecentSearch e) => e.id == id);
  }

  @override
  Future<void> clearRecentSearches() async {
    entries.clear();
  }
}
