import 'dart:io';
import 'dart:typed_data';

import '../../core/utils/archive_paths.dart';
import '../models/import_models.dart';
import '../repositories/picker_port.dart';
import '../repositories/screenshot_repository.dart';
import '../models/screenshot.dart';
import 'archive_storage_service.dart';
import 'duplicate_detector.dart';
import 'image_validator.dart';

typedef ImportProgressCallback =
    void Function(int saved, int failed, String currentName);

/// Imports picked images into the private archive as independent records.
/// Copy failure never produces a ready or misleading record. Original gallery
/// files are only read, never modified or deleted.
class ImportService {
  ImportService({
    required this.repository,
    required this.storage,
    required this.picker,
    this.validator = const ImageValidator(),
    DuplicateDetector? duplicateDetector,
  }) : detector =
           duplicateDetector ??
           DuplicateDetector(repository: repository, storage: storage);

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;
  final ImagePickerPort picker;
  final ImageValidator validator;
  final DuplicateDetector detector;

  /// Opens the system picker and imports the selection. Returns null when the
  /// user cancels or selects nothing (no records are created).
  Future<ImportSummary?> pickAndImport({
    ImportProgressCallback? onProgress,
    int? folderId,
  }) async {
    final List<PickedImage> picked = await picker.pickImages();
    if (picked.isEmpty) return null;
    return importPicked(picked, onProgress: onProgress, folderId: folderId);
  }

  /// Imports images recovered from a lost Android picker result.
  Future<ImportSummary?> recoverLost({ImportProgressCallback? onProgress}) async {
    final List<PickedImage> picked = await picker.retrieveLostImages();
    if (picked.isEmpty) return null;
    return importPicked(picked, onProgress: onProgress);
  }

  Future<ImportSummary> importPicked(
    List<PickedImage> picked, {
    ImportProgressCallback? onProgress,
    int? folderId,
  }) async {
    final List<ImportItemResult> results = <ImportItemResult>[];
    int saved = 0;
    int failed = 0;
    for (final PickedImage image in picked) {
      onProgress?.call(saved, failed, image.name);
      final ImportItemResult result = await _importOne(image, folderId);
      results.add(result);
      if (result.succeeded) {
        saved++;
      } else if (!result.isDuplicate) {
        failed++;
      }
      onProgress?.call(saved, failed, image.name);
    }
    return ImportSummary(saved: saved, failed: failed, items: results);
  }

  Future<ImportItemResult> _importOne(PickedImage image, int? folderId) async {
    final String filename = image.name.trim().isEmpty
        ? 'image'
        : image.name.trim();

    Uint8List bytes;
    try {
      final File source = File(image.sourcePath);
      if (!await source.exists()) {
        return ImportItemResult.failure(
          originalFilename: filename,
          failure: ImportFailureCode.readFailed,
        );
      }
      bytes = await source.readAsBytes();
    } catch (_) {
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.readFailed,
      );
    }

    if (bytes.isEmpty) {
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.readFailed,
      );
    }

    final String? extension = detectImageExtension(bytes);
    if (extension == null) {
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.unsupportedFormat,
      );
    }

    if (!await validator.isReadableImage(bytes)) {
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.unreadableImage,
      );
    }

    // Exact duplicate check on the validated bytes before any archive write,
    // row creation or OCR. Streamed SHA-256 plus byte-for-byte verification.
    final String digest = detector.hashBytesStreamed(bytes);
    Screenshot? duplicate;
    try {
      duplicate = await detector.findDuplicate(
        bytes: bytes,
        sha256Hex: digest,
      );
    } catch (_) {
      duplicate = null;
    }
    if (duplicate != null) {
      return ImportItemResult.duplicate(
        originalFilename: filename,
        existingId: duplicate.id,
      );
    }

    String relativePath;
    try {
      relativePath = await storage.allocateRelativePath(extension);
    } catch (_) {
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.copyFailed,
      );
    }

    int id;
    try {
      id = await repository.createImporting(
        imagePath: relativePath,
        originalFilename: filename,
        importedAt: DateTime.now().toUtc(),
        folderId: folderId,
      );
    } catch (_) {
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.commitFailed,
      );
    }

    try {
      final int size = await storage.writeArchiveCopy(
        relativePath: relativePath,
        bytes: bytes,
      );
      await repository.markReady(
        id,
        size,
        DateTime.now().toUtc(),
        contentSha256: digest,
      );
      return ImportItemResult.success(originalFilename: filename, id: id);
    } on ArchiveStorageException catch (error) {
      await _rollback(id, relativePath);
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: error.storageFull
            ? ImportFailureCode.storageFull
            : ImportFailureCode.copyFailed,
      );
    } catch (_) {
      await _rollback(id, relativePath);
      return ImportItemResult.failure(
        originalFilename: filename,
        failure: ImportFailureCode.commitFailed,
      );
    }
  }

  Future<void> _rollback(int id, String relativePath) async {
    try {
      await storage.deleteArchiveFile(relativePath);
    } catch (_) {
      // Startup reconciliation handles any file left behind.
    }
    try {
      await repository.removeIncomplete(id);
    } catch (_) {
      // Row stays `importing`; startup reconciliation cleans it.
    }
  }
}
