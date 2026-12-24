import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/app_dependencies.dart';
import 'package:resibobai/app/import_controller.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/import_service.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

AppDependencies _deps(SettingsController settings, FakeSettingsRepository repo) {
  final FakeScreenshotRepository screenshots = FakeScreenshotRepository();
  final ArchiveStorageService storage = ArchiveStorageService(
    rootPath: Directory.systemTemp.createTempSync('resibobai_persist_').path,
  );
  return AppDependencies(
    settings: settings,
    screenshots: screenshots,
    storage: storage,
    importController: ImportController(
      service: ImportService(
        repository: screenshots,
        storage: storage,
        picker: EmptyImagePicker(),
      ),
    ),
  );
}

void main() {
  test('normalizes text and filenames consistently', () {
    expect(normalizeText('  Hello   WORLD\n\tAgain '), 'hello world again');
    expect(normalizeText(''), '');
    expect(normalizeFilename('Screenshot_2026 01.PNG'), 'screenshot_2026 01.png');
  });

  testWidgets('onboarding completion persists across app restart', (tester) async {
    final FakeSettingsRepository repo = FakeSettingsRepository(<String, String>{
      AppStrings.keyOnboardingCompleted: 'false',
    });

    final SettingsController first = SettingsController(repo);
    await first.load();
    await tester.pumpWidget(
      ResiboBaiApp(
        dependencies: _deps(first, repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboarding1Title), findsOneWidget);

    await tester.tap(find.text(AppStrings.skip));
    await tester.pumpAndSettle();
    expect(repo.values[AppStrings.keyOnboardingCompleted], 'true');

    // Simulated restart: new controller and app from the same persisted store.
    final SettingsController second = SettingsController(repo);
    await second.load();
    await tester.pumpWidget(
      ResiboBaiApp(
        key: const ValueKey('restart'),
        dependencies: _deps(second, repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.homeHeadline), findsOneWidget);
  });

  testWidgets('theme choice persists and restores after restart', (tester) async {
    final FakeSettingsRepository repo = FakeSettingsRepository(<String, String>{
      AppStrings.keyOnboardingCompleted: 'true',
    });
    final SettingsController first = SettingsController(repo);
    await first.load();
    await tester.pumpWidget(
      ResiboBaiApp(
        dependencies: _deps(first, repo),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(AppStrings.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.themeDark));
    await tester.pumpAndSettle();
    expect(repo.values[AppStrings.keyThemeMode], 'dark');

    final SettingsController second = SettingsController(repo);
    await second.load();
    await tester.pumpWidget(
      ResiboBaiApp(
        key: const ValueKey('restart'),
        dependencies: _deps(second, repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(second.themeMode, ThemeMode.dark);
    final BuildContext context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.dark);
  });
}
