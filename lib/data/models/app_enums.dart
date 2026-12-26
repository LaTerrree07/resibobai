/// Database-backed enums and their stored string values.
library;

enum OcrStatus {
  pending('pending'),
  processing('processing'),
  recognized('recognized'),
  noText('no_text'),
  failed('failed');

  const OcrStatus(this.dbValue);
  final String dbValue;

  static OcrStatus fromDb(String value) =>
      OcrStatus.values.firstWhere((e) => e.dbValue == value);
}

enum CategorySource {
  automatic('automatic'),
  manual('manual');

  const CategorySource(this.dbValue);
  final String dbValue;

  static CategorySource fromDb(String value) =>
      CategorySource.values.firstWhere((e) => e.dbValue == value);
}

enum LifecycleStatus {
  importing('importing'),
  ready('ready'),
  deleting('deleting');

  const LifecycleStatus(this.dbValue);
  final String dbValue;

  static LifecycleStatus fromDb(String value) =>
      LifecycleStatus.values.firstWhere((e) => e.dbValue == value);
}

enum LibraryViewMode {
  grid('grid'),
  list('list');

  const LibraryViewMode(this.dbValue);
  final String dbValue;

  static LibraryViewMode fromDb(String value) =>
      LibraryViewMode.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => LibraryViewMode.grid,
      );
}

enum LibrarySortOrder {
  newestFirst('newest_first'),
  oldestFirst('oldest_first');

  const LibrarySortOrder(this.dbValue);
  final String dbValue;

  static LibrarySortOrder fromDb(String value) =>
      LibrarySortOrder.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => LibrarySortOrder.newestFirst,
      );
}

ThemeModeDb themeModeFromDb(String value) => switch (value) {
  'light' => ThemeModeDb.light,
  'dark' => ThemeModeDb.dark,
  _ => ThemeModeDb.system,
};

/// Persisted theme choice values. Mapped to Flutter's `ThemeMode` in the app
/// layer so data code does not depend on Flutter widgets.
enum ThemeModeDb {
  light('light'),
  dark('dark'),
  system('system');

  const ThemeModeDb(this.dbValue);
  final String dbValue;
}
