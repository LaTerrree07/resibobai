import 'package:flutter/material.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';


import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'app/settings_controller.dart';
import 'data/services/resibo_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Use the Android system photo picker (no broad gallery permission).
  final ImagePickerPlatform pickerPlatform = ImagePickerPlatform.instance;
  if (pickerPlatform is ImagePickerAndroid) {
    pickerPlatform.useAndroidPhotoPicker = true;
  }

  final ResiboDatabase database = ResiboDatabase();
  await database.open();

  final SettingsController settings = SettingsController(database);
  await settings.load();

  runApp(
    ResiboBaiApp(
      dependencies: AppDependencies(
        settings: settings,
        screenshots: database,
      ),
    ),
  );
}
