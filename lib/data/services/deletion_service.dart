import '../models/app_enums.dart';
import '../models/screenshot.dart';
import '../repositories/screenshot_repository.dart';
import 'archive_storage_service.dart';

enum DeleteResult { deleted, failed }

/// Single-item deletion: mark deleting, remove only the app-managed archive
/// file, then remove the row. If the file or row step fails, the row stays in
/// the `deleting` state so startup reconciliation resumes it. Gallery
/// originals are never touched.
class ScreenshotDeletionService {
  ScreenshotDeletionService({
    required this.repository,
    required this.storage,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;
  final DateTime Function() _clock;

  Future<DeleteResult> deleteById(int id) async {
    final Screenshot? row;
    try {
      row = await repository.getById(id);
    } catch (_) {
      return DeleteResult.failed;
    }
    if (row == null) return DeleteResult.deleted;
    if (row.lifecycleStatus == LifecycleStatus.importing) {
      return DeleteResult.failed;
    }
    if (row.lifecycleStatus == LifecycleStatus.ready) {
      bool marked;
      try {
        marked = await repository.markDeleting(id, _clock().toUtc());
      } catch (_) {
        return DeleteResult.failed;
      }
      if (!marked) return DeleteResult.failed;
    }
    try {
      await storage.deleteArchiveFile(row.imagePath);
    } catch (_) {
      return DeleteResult.failed;
    }
    try {
      await repository.removeRecord(id);
    } catch (_) {
      return DeleteResult.failed;
    }
    return DeleteResult.deleted;
  }
}
