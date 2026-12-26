/// Key-value settings storage. Production implementation is SQLite-backed
/// (M04); tests use fakes.
abstract interface class SettingsRepository {
  Future<String?> getValue(String key);
  Future<void> setValue(String key, String value);
}
