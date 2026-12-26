import 'dart:typed_data';

import '../../core/utils/archive_paths.dart';
import '../models/screenshot.dart';
import '../repositories/screenshot_repository.dart';
import 'archive_storage_service.dart';
import 'image_validator.dart';

class StartupReconcileReport {
  const StartupReconcileReport({
    this.promotedImports = 0,
    this.removedIncomplete = 0,
    this.completedDeletions = 0,
    this.removedTempFiles = 0,
    this.unknownFiles = const <String>[],
  });

  final int promotedImports;
  final int removedIncomplete;
  final int completedDeletions;
  final int removedTempFiles;

  /// Files present in the image archive with no matching database record.
  /// Reported only; never deleted automatically.
  final List<String> unknownFiles;
}

/// Startup reconciliation runs before the OCR queue. It only touches managed
/// archive paths and known records, never unknown files or gallery originals.
class StartupReconciler {
  StartupReconciler({
    required this.repository,
    required this.storage,
    this.validator = const ImageValidator(),
  });

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;
  final ImageValidator validator;

  Future<StartupReconcileReport> run() async {
    await storage.ensureDirectories();
    final int removedTemps = await storage.cleanupTempFiles();

    int promoted = 0;
    int removedIncomplete = 0;
    int completedDeletions = 0;

    final List<Screenshot> importing = await repository.importingScreenshots();
    for (final Screenshot row in importing) {
      try {
        if (await storage.exists(row.imagePath)) {
          final Uint8List bytes = await storage.readArchiveBytes(row.imagePath);
          final String? extension = detectImageExtension(bytes);
          final bool extensionMatches =
              extension != null &&
              row.imagePath.toLowerCase().endsWith('.$extension');
          if (extensionMatches && await validator.isReadableImage(bytes)) {
            await repository.markReady(
              row.id,
              bytes.length,
              DateTime.now().toUtc(),
            );
            promoted++;
            continue;
          }
          await storage.deleteArchiveFile(row.imagePath);
        }
        await repository.removeIncomplete(row.id);
        removedIncomplete++;
      } catch (_) {
        // Leave the row for the next startup if reconciliation cannot proceed.
      }
    }

    final List<Screenshot> deleting = await repository.deletingScreenshots();
    for (final Screenshot row in deleting) {
      try {
        await storage.deleteArchiveFile(row.imagePath);
        await repository.removeRecord(row.id);
        completedDeletions++;
      } catch (_) {
        // Deletion remains `deleting` and is resumed on next startup.
      }
    }

    final Set<String> known = (await repository.allImagePaths())
        .map(toPosixRelativePath)
        .toSet();
    final List<String> files = await storage.listRelativeFiles();
    final List<String> unknown = files
        .where((String f) => !known.contains(f))
        .toList(growable: false);

    return StartupReconcileReport(
      promotedImports: promoted,
      removedIncomplete: removedIncomplete,
      completedDeletions: completedDeletions,
      removedTempFiles: removedTemps,
      unknownFiles: unknown,
    );
  }
}
