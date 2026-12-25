import '../data/repositories/screenshot_repository.dart';
import '../data/repositories/search_history_repository.dart';
import '../data/services/archive_storage_service.dart';
import '../data/services/batch_actions_service.dart';
import '../data/services/deletion_service.dart';
import '../data/services/ocr_queue.dart';
import '../data/services/share_port.dart';
import '../data/services/startup_reconciler.dart';
import 'import_controller.dart';
import 'settings_controller.dart';

/// Shared application dependencies, injected through constructors.
class AppDependencies {
  AppDependencies({
    required this.settings,
    required this.screenshots,
    required this.storage,
    required this.importController,
    this.startupReport,
    this.ocrQueue,
    this.sharePort,
    this.deletionService,
    this.batchActions,
    this.searchHistory,
  });

  final SettingsController settings;
  final ScreenshotRepository screenshots;
  final ArchiveStorageService storage;
  final ImportController importController;
  final StartupReconcileReport? startupReport;

  /// Sequential on-device OCR worker. Null in tests that do not exercise OCR.
  final OcrQueue? ocrQueue;

  /// Explicit share sheet port. Null in tests that do not exercise sharing.
  final SharePort? sharePort;

  /// Single-item deletion service. Null in tests that do not exercise deletion.
  final ScreenshotDeletionService? deletionService;

  /// Batch screenshot actions (category, favorite, share, delete).
  final BatchActionsService? batchActions;

  /// Local opt-in recent-search storage. Null in tests that do not exercise
  /// search history.
  final SearchHistoryRepository? searchHistory;
}
