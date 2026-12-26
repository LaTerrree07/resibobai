import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'app/import_controller.dart';
import 'app/settings_controller.dart';
import 'core/utils/license_registry.dart';
import 'data/services/archive_storage_service.dart';
import 'data/services/batch_actions_service.dart';
import 'data/services/categorizer.dart';
import 'data/services/deletion_service.dart';
import 'data/services/duplicate_detector.dart';
import 'data/services/image_picker_service.dart';
import 'data/services/import_service.dart';
import 'data/services/ocr_engine.dart';
import 'data/services/ocr_queue.dart';
import 'data/services/resibo_database.dart';
import 'data/services/share_port.dart';
import 'data/services/startup_reconciler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerBundledLicenses();
  // Use the Android system photo picker (no broad gallery permission).
  final ImagePickerPlatform pickerPlatform = ImagePickerPlatform.instance;
  if (pickerPlatform is ImagePickerAndroid) {
    pickerPlatform.useAndroidPhotoPicker = true;
  }

  final ResiboDatabase database = ResiboDatabase();
  await database.open();

  final ArchiveStorageService storage = await ArchiveStorageService.create();
  await storage.ensureDirectories();

  // Startup reconciliation runs before any OCR work.
  final StartupReconciler reconciler = StartupReconciler(
    repository: database,
    storage: storage,
  );
  final StartupReconcileReport startupReport = await reconciler.run();

  final ImportService importService = ImportService(
    repository: database,
    storage: storage,
    picker: ImagePickerService(),
  );
  final ImportController importController = ImportController(
    service: importService,
  );

  final SettingsController settings = SettingsController(
    database,
    searchHistory: database,
  );
  await settings.load();

  // Bundled approved keyword dictionary for automatic categorization.
  final String dictionary = await rootBundle.loadString(
    'assets/keywords/KEYWORD_DICTIONARY.json',
  );
  final CategoryRuleSet rules = CategoryRuleSet.fromJsonString(dictionary);

  final OcrQueue ocrQueue = OcrQueue(
    repository: database,
    storage: storage,
    engine: MlKitOcrEngine(),
    rules: rules,
  );

  final ScreenshotDeletionService deletionService = ScreenshotDeletionService(
    repository: database,
    storage: storage,
  );
  final SharePlusPort sharePort = SharePlusPort();
  final BatchActionsService batchActions = BatchActionsService(
    repository: database,
    storage: storage,
    deletionService: deletionService,
    sharePort: sharePort,
  );

  runApp(
    ResiboBaiApp(
      dependencies: AppDependencies(
        settings: settings,
        screenshots: database,
        storage: storage,
        importController: importController,
        startupReport: startupReport,
        ocrQueue: ocrQueue,
        sharePort: sharePort,
        deletionService: deletionService,
        batchActions: batchActions,
        searchHistory: database,
      ),
    ),
  );
  // Reset interrupted OCR rows and drain pending work while the app is active.
  unawaited(ocrQueue.start());
  // Bounded foreground backfill of content hashes for legacy ready records.
  unawaited(
    HashBackfillService(
      repository: database,
      storage: storage,
    ).run().catchError((Object _) => 0),
  );
}
