import 'package:flutter/material.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';


import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'app/settings_controller.dart';
import 'data/services/session_settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Use the Android system photo picker (no broad gallery permission).
  final ImagePickerPlatform pickerPlatform = ImagePickerPlatform.instance;
  if (pickerPlatform is ImagePickerAndroid) {
    pickerPlatform.useAndroidPhotoPicker = true;
  }

  // M03 temporary session settings store; M04 replaces this with SQLite.
  final SettingsController settings = SettingsController(SessionSettingsStore());
  await settings.load();

  runApp(
    ResiboBaiApp(
      dependencies: AppDependencies(settings: settings),
    ),
  );
}
