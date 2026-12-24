import 'package:flutter/material.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'app/import_controller.dart';
import 'app/settings_controller.dart';
import 'data/services/archive_storage_service.dart';
import 'data/services/image_picker_service.dart';
import 'data/services/import_service.dart';
import 'data/services/resibo_database.dart';
import 'data/services/startup_reconciler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  final SettingsController settings = SettingsController(database);
  await settings.load();

  runApp(
    ResiboBaiApp(
      dependencies: AppDependencies(
        settings: settings,
        screenshots: database,
        storage: storage,
        importController: importController,
        startupReport: startupReport,
      ),
    ),
  );
}
