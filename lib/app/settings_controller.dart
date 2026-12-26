import 'package:flutter/material.dart';

import '../core/constants/app_strings.dart';
import '../data/models/app_enums.dart';
import '../data/repositories/search_history_repository.dart';
import '../data/repositories/settings_repository.dart';

/// App-wide persisted settings: theme mode, onboarding completion and library
/// view/sort preferences. Notifies listeners after successful persistence.
class SettingsController extends ChangeNotifier {
  SettingsController(this._repository, {this.searchHistory});

  final SettingsRepository _repository;
  final SearchHistoryRepository? searchHistory;

  ThemeMode _themeMode = ThemeMode.system;
  bool _onboardingCompleted = false;
  LibraryViewMode _libraryViewMode = LibraryViewMode.grid;
  LibrarySortOrder _librarySortOrder = LibrarySortOrder.newestFirst;
  bool _searchHistoryEnabled = false;

  ThemeMode get themeMode => _themeMode;
  bool get onboardingCompleted => _onboardingCompleted;
  LibraryViewMode get libraryViewMode => _libraryViewMode;
  LibrarySortOrder get librarySortOrder => _librarySortOrder;

  /// Opt-in local search history. Off by default for privacy.
  bool get searchHistoryEnabled => _searchHistoryEnabled;

  /// Loads persisted settings. Missing or invalid values use approved
  /// defaults (system theme, onboarding not completed, grid, newest first).
  Future<void> load() async {
    final String? theme = await _repository.getValue(AppStrings.keyThemeMode);
    final String? onboarding =
        await _repository.getValue(AppStrings.keyOnboardingCompleted);
    final String? viewMode =
        await _repository.getValue(AppStrings.keyLibraryViewMode);
    final String? sortOrder =
        await _repository.getValue(AppStrings.keyLibrarySortOrder);
    final String? searchHistory =
        await _repository.getValue(AppStrings.keySearchHistoryEnabled);

    _themeMode = switch (themeModeFromDb(theme ?? 'system')) {
      ThemeModeDb.light => ThemeMode.light,
      ThemeModeDb.dark => ThemeMode.dark,
      ThemeModeDb.system => ThemeMode.system,
    };
    _onboardingCompleted = onboarding == 'true';
    _libraryViewMode = LibraryViewMode.fromDb(viewMode ?? 'grid');
    _librarySortOrder = LibrarySortOrder.fromDb(sortOrder ?? 'newest_first');
    _searchHistoryEnabled = searchHistory == 'true';
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    final String value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _repository.setValue(AppStrings.keyThemeMode, value);
    _themeMode = mode;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    if (_onboardingCompleted) return;
    await _repository.setValue(AppStrings.keyOnboardingCompleted, 'true');
    _onboardingCompleted = true;
    notifyListeners();
  }

  Future<void> setLibraryViewMode(LibraryViewMode mode) async {
    if (_libraryViewMode == mode) return;
    await _repository.setValue(AppStrings.keyLibraryViewMode, mode.dbValue);
    _libraryViewMode = mode;
    notifyListeners();
  }

  Future<void> setLibrarySortOrder(LibrarySortOrder order) async {
    if (_librarySortOrder == order) return;
    await _repository.setValue(AppStrings.keyLibrarySortOrder, order.dbValue);
    _librarySortOrder = order;
    notifyListeners();
  }

  /// Enables or disables local search history. Disabling clears all stored
  /// history before the preference is saved.
  Future<void> setSearchHistoryEnabled(bool enabled) async {
    if (_searchHistoryEnabled == enabled) return;
    if (!enabled) {
      await searchHistory?.clearRecentSearches();
    }
    await _repository.setValue(
      AppStrings.keySearchHistoryEnabled,
      enabled ? 'true' : 'false',
    );
    _searchHistoryEnabled = enabled;
    notifyListeners();
  }
}
