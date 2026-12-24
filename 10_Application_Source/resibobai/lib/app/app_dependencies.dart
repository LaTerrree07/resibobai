import '../data/repositories/screenshot_repository.dart';
import '../data/services/archive_storage_service.dart';
import '../data/services/startup_reconciler.dart';
import 'import_controller.dart';
import 'settings_controller.dart';

/// Shared application dependencies, injected through constructors.
/// Extended in later milestones with OCR, rules and sharing services.
class AppDependencies {
  AppDependencies({
    required this.settings,
    required this.screenshots,
    required this.storage,
    required this.importController,
    this.startupReport,
  });

  final SettingsController settings;
  final ScreenshotRepository screenshots;
  final ArchiveStorageService storage;
  final ImportController importController;
  final StartupReconcileReport? startupReport;
}
