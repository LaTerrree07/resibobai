import '../data/repositories/screenshot_repository.dart';
import 'settings_controller.dart';

/// Shared application dependencies, injected through constructors.
/// Extended in later milestones with storage, repositories and services.
class AppDependencies {
  AppDependencies({required this.settings, required this.screenshots});

  final SettingsController settings;
  final ScreenshotRepository screenshots;
}
