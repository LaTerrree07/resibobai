import 'dart:io';

import 'package:flutter/material.dart';
import 'package:resibobai/app/app_dependencies.dart';
import 'package:resibobai/app/import_controller.dart';
import 'package:resibobai/app/settings_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/data/repositories/picker_port.dart';
import 'package:resibobai/data/repositories/screenshot_repository.dart';
import 'package:resibobai/data/repositories/search_history_repository.dart';
import 'package:resibobai/data/repositories/settings_repository.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/batch_actions_service.dart';
import 'package:resibobai/data/services/deletion_service.dart';
import 'package:resibobai/data/services/import_service.dart';
import 'package:resibobai/data/services/ocr_queue.dart';
import 'package:resibobai/data/services/share_port.dart';

import 'fake_repository.dart';
import 'fake_search_history.dart';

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

class EmptyImagePicker implements ImagePickerPort {
  EmptyImagePicker([this.images = const <PickedImage>[]]);
  final List<PickedImage> images;

  @override
  Future<List<PickedImage>> pickImages() async => images;

  @override
  Future<List<PickedImage>> retrieveLostImages() async => const <PickedImage>[];
}

Future<AppDependencies> buildTestDependencies({
  bool onboardingCompleted = true,
  ThemeMode themeMode = ThemeMode.system,
  Map<String, String>? extraSettings,
  FakeSettingsRepository? settingsRepository,
  ScreenshotRepository? screenshots,
  ArchiveStorageService? storage,
  ImagePickerPort? picker,
  ImportController? importController,
  OcrQueue? ocrQueue,
  SharePort? sharePort,
  ScreenshotDeletionService? deletionService,
  BatchActionsService? batchActions,
  SearchHistoryRepository? searchHistory,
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
  final SearchHistoryRepository historyRepository =
      searchHistory ?? FakeSearchHistoryRepository();
  final SettingsController settings = SettingsController(
    settingsRepository ?? FakeSettingsRepository(values),
    searchHistory: historyRepository,
  );
  await settings.load();
  final ScreenshotRepository repository =
      screenshots ?? FakeScreenshotRepository();
  final ArchiveStorageService storageService =
      storage ??
      ArchiveStorageService(
        rootPath: Directory.systemTemp.createTempSync('resibobai_test_').path,
      );
  final ImportController controller =
      importController ??
      ImportController(
        service: ImportService(
          repository: repository,
          storage: storageService,
          picker: picker ?? EmptyImagePicker(),
        ),
      );
  final ScreenshotDeletionService effectiveDeletion =
      deletionService ??
      ScreenshotDeletionService(repository: repository, storage: storageService);
  return AppDependencies(
    settings: settings,
    screenshots: repository,
    storage: storageService,
    importController: controller,
    ocrQueue: ocrQueue,
    sharePort: sharePort,
    deletionService: deletionService,
    batchActions:
        batchActions ??
        BatchActionsService(
          repository: repository,
          storage: storageService,
          deletionService: effectiveDeletion,
          sharePort: sharePort,
        ),
    searchHistory: historyRepository,
  );
}
