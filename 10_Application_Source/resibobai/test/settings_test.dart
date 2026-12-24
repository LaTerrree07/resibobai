import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/core/constants/app_strings.dart';

import 'support/test_app.dart';

void main() {
  test('loads approved defaults when settings are missing', () async {
    final FakeSettingsRepository repo = FakeSettingsRepository();
    final SettingsController controller = SettingsController(repo);
    await controller.load();
    expect(controller.themeMode, ThemeMode.system);
    expect(controller.onboardingCompleted, isFalse);
    expect(controller.libraryViewMode.dbValue, 'grid');
    expect(controller.librarySortOrder.dbValue, 'newest_first');
  });

  test('persists theme mode, onboarding and library preferences', () async {
    final FakeSettingsRepository repo = FakeSettingsRepository();
    final SettingsController controller = SettingsController(repo);
    await controller.load();

    await controller.setThemeMode(ThemeMode.dark);
    await controller.completeOnboarding();
    await controller.setLibraryViewMode(LibraryViewMode.list);
    await controller.setLibrarySortOrder(LibrarySortOrder.oldestFirst);

    expect(repo.values[AppStrings.keyThemeMode], 'dark');
    expect(repo.values[AppStrings.keyOnboardingCompleted], 'true');
    expect(repo.values[AppStrings.keyLibraryViewMode], 'list');
    expect(repo.values[AppStrings.keyLibrarySortOrder], 'oldest_first');

    final SettingsController reloaded = SettingsController(repo);
    await reloaded.load();
    expect(reloaded.themeMode, ThemeMode.dark);
    expect(reloaded.onboardingCompleted, isTrue);
    expect(reloaded.libraryViewMode, LibraryViewMode.list);
    expect(reloaded.librarySortOrder, LibrarySortOrder.oldestFirst);
  });

  test('invalid stored values fall back to defaults', () async {
    final SettingsController controller = SettingsController(
      FakeSettingsRepository(<String, String>{
        AppStrings.keyThemeMode: 'unknown',
        AppStrings.keyLibraryViewMode: 'mosaic',
        AppStrings.keyLibrarySortOrder: 'random',
      }),
    );
    await controller.load();
    expect(controller.themeMode, ThemeMode.system);
    expect(controller.libraryViewMode, LibraryViewMode.grid);
    expect(controller.librarySortOrder, LibrarySortOrder.newestFirst);
  });
}
