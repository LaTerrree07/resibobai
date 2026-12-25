import '../models/app_enums.dart';
import '../repositories/screenshot_repository.dart';
import 'archive_storage_service.dart';
import 'deletion_service.dart';
import 'share_port.dart';

/// Per-item result for batch operations.
class BatchActionResult {
  const BatchActionResult({
    required this.succeeded,
    required this.failedIds,
  });

  final int succeeded;
  final List<int> failedIds;

  int get failed => failedIds.length;
  bool get allSucceeded => failedIds.isEmpty;
}

/// Result of a batch share attempt. When any file is unavailable nothing is
/// shared and [missingIds] lists the unavailable selection.
class BatchShareResult {
  const BatchShareResult({required this.shared, this.missingIds = const <int>[]});

  final bool shared;
  final List<int> missingIds;
}

/// Safe multi-screenshot operations: DB-only category/favorite updates in one
/// transaction, explicit native share with a 10-image cap and pre-flight file
/// check, and serial deletion through the existing single-item deletion
/// lifecycle. Original gallery images are never touched.
class BatchActionsService {
  BatchActionsService({
    required this.repository,
    required this.storage,
    required this.deletionService,
    this.sharePort,
  });

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;
  final ScreenshotDeletionService deletionService;
  final SharePort? sharePort;

  static const int maxShareImages = 10;
  static const int maxSelection = 50;

  Future<BatchActionResult> setCategory(
    List<int> ids,
    int categoryId,
  ) async {
    try {
      final int updated = await repository.updateCategoryMany(
        ids,
        categoryId,
        updatedAt: DateTime.now().toUtc(),
      );
      final Set<int> done = ids.take(updated).toSet();
      return BatchActionResult(
        succeeded: updated,
        failedIds: ids.where((id) => !done.contains(id)).toList(),
      );
    } catch (_) {
      return BatchActionResult(succeeded: 0, failedIds: List<int>.of(ids));
    }
  }

  Future<BatchActionResult> setFavorite(List<int> ids, bool favorite) async {
    try {
      final int updated = await repository.setFavoriteMany(
        ids,
        favorite,
        updatedAt: DateTime.now().toUtc(),
      );
      final Set<int> done = ids.take(updated).toSet();
      return BatchActionResult(
        succeeded: updated,
        failedIds: ids.where((id) => !done.contains(id)).toList(),
      );
    } catch (_) {
      return BatchActionResult(succeeded: 0, failedIds: List<int>.of(ids));
    }
  }

  /// Moves up to [maxSelection] ready screenshots to [folderId] (null for
  /// Unfiled) in one repository transaction, then reports accurate per-item
  /// success for ready rows whose folder now matches.
  Future<BatchActionResult> moveToFolder(List<int> ids, int? folderId) async {
    final List<int> unique = <int>[];
    final Set<int> seen = <int>{};
    for (final int id in ids) {
      if (seen.add(id)) unique.add(id);
    }
    if (unique.isEmpty) {
      return const BatchActionResult(succeeded: 0, failedIds: <int>[]);
    }
    if (unique.length > maxSelection) {
      return BatchActionResult(succeeded: 0, failedIds: List<int>.of(unique));
    }
    try {
      await repository.moveScreenshotsToFolder(
        unique,
        folderId,
        updatedAt: DateTime.now().toUtc(),
      );
    } catch (_) {
      return BatchActionResult(succeeded: 0, failedIds: List<int>.of(unique));
    }
    int succeeded = 0;
    final List<int> failed = <int>[];
    for (final int id in unique) {
      try {
        final row = await repository.getById(id);
        if (row != null &&
            row.lifecycleStatus == LifecycleStatus.ready &&
            row.folderId == folderId) {
          succeeded++;
        } else {
          failed.add(id);
        }
      } catch (_) {
        failed.add(id);
      }
    }
    return BatchActionResult(succeeded: succeeded, failedIds: failed);
  }

  /// Shares up to [maxShareImages] ready screenshots. All selected archive
  /// files must exist before the share sheet opens; otherwise nothing is
  /// shared and the unavailable IDs are returned for reselection.
  Future<BatchShareResult> share(List<int> ids) async {
    if (ids.length > maxShareImages) {
      return BatchShareResult(shared: false, missingIds: List<int>.of(ids));
    }
    if (sharePort == null) return const BatchShareResult(shared: false);
    final List<String> paths = <String>[];
    final List<int> missing = <int>[];
    for (final int id in ids) {
      try {
        final row = await repository.getById(id);
        if (row == null) {
          missing.add(id);
          continue;
        }
        final String absolute = storage.absolutePathFor(row.imagePath);
        if (!await storage.exists(row.imagePath)) {
          missing.add(id);
          continue;
        }
        paths.add(absolute);
      } catch (_) {
        missing.add(id);
      }
    }
    if (missing.isNotEmpty || paths.isEmpty) {
      return BatchShareResult(shared: false, missingIds: missing);
    }
    try {
      await sharePort!.shareFiles(absolutePaths: paths);
      return const BatchShareResult(shared: true);
    } catch (_) {
      return const BatchShareResult(shared: false);
    }
  }

  /// Deletes archive copies one record at a time through the existing safe
  /// deletion lifecycle. Returns accurate per-item success and failure counts.
  Future<BatchActionResult> delete(
    List<int> ids, {
    void Function(int done, int total)? onProgress,
  }) async {
    int succeeded = 0;
    final List<int> failed = <int>[];
    int done = 0;
    for (final int id in ids) {
      DeleteResult result;
      try {
        result = await deletionService.deleteById(id);
      } catch (_) {
        result = DeleteResult.failed;
      }
      if (result == DeleteResult.deleted) {
        succeeded++;
      } else {
        failed.add(id);
      }
      done++;
      onProgress?.call(done, ids.length);
    }
    return BatchActionResult(succeeded: succeeded, failedIds: failed);
  }
}
