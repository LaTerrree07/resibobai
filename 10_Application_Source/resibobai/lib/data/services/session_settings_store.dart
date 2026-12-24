import '../repositories/settings_repository.dart';

/// Temporary M03 settings store held only in memory for the current app
/// session. M04 replaces it with the SQLite-backed store. It is not a
/// database and does not persist across restarts.
class SessionSettingsStore implements SettingsRepository {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> getValue(String key) async => _values[key];

  @override
  Future<void> setValue(String key, String value) async {
    _values[key] = value;
  }
}
