import 'package:flutter/material.dart';
import 'package:resibobai/app/app_dependencies.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/data/repositories/screenshot_repository.dart';
import 'package:resibobai/data/repositories/settings_repository.dart';

import 'fake_repository.dart';

class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([Map<String, String>? initial])
    : values = <String, String>{...?initial};

  final Map<String, String> values;
  int writes = 0;

  @override
  Future<String?> getValue(String key) async => values[key];

  @override
  Future<void> setValue(String key, String value) async {
    writes++;
    values[key] = value;
  }
}

Future<AppDependencies> buildTestDependencies({
  bool onboardingCompleted = true,
  ThemeMode themeMode = ThemeMode.system,
  Map<String, String>? extraSettings,
  FakeSettingsRepository? settingsRepository,
  ScreenshotRepository? screenshots,
}) async {
  final Map<String, String> values = <String, String>{
    AppStrings.keyOnboardingCompleted: onboardingCompleted ? 'true' : 'false',
    AppStrings.keyThemeMode: switch (themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    },
    ...?extraSettings,
  };
  final SettingsController settings = SettingsController(
    settingsRepository ?? FakeSettingsRepository(values),
  );
  await settings.load();
  return AppDependencies(
    settings: settings,
    screenshots: screenshots ?? FakeScreenshotRepository(),
  );
}
