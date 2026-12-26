/// One locally stored recent search query.
class RecentSearch {
  const RecentSearch({
    required this.id,
    required this.queryKey,
    required this.displayQuery,
    required this.lastUsedAt,
  });

  final int id;

  /// Normalized query used to avoid duplicate entries.
  final String queryKey;

  /// Query text as the user last submitted it.
  final String displayQuery;
  final DateTime lastUsedAt;
}
