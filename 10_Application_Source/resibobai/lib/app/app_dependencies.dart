import 'settings_controller.dart';

/// Shared application dependencies, injected through constructors.
/// Extended in later milestones with storage, repositories and services.
class AppDependencies {
  AppDependencies({required this.settings});

  final SettingsController settings;
}
