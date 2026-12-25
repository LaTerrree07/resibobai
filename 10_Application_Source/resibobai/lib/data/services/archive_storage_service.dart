import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/utils/archive_paths.dart';

class ArchiveStorageException implements Exception {
  ArchiveStorageException(this.code, {this.storageFull = false});

  final String code;
  final bool storageFull;

  @override
  String toString() => 'ArchiveStorageException($code)';
}

/// Private app-managed image archive under the app support directory:
/// `<application support>/archive/images/...`. Only relative paths are stored
/// in the database. All file operations reject traversal and symlink escapes.
class ArchiveStorageService {
  ArchiveStorageService({required String rootPath})
    : rootPath = p.normalize(p.absolute(rootPath));

  static Future<ArchiveStorageService> create() async {
    final Directory support = await getApplicationSupportDirectory();
    return ArchiveStorageService(rootPath: p.join(support.path, 'archive'));
  }

  final String rootPath;

  String get imagesDirectory => p.join(rootPath, archiveImagesDirectory);

  Future<void> ensureDirectories() async {
    await Directory(imagesDirectory).create(recursive: true);
  }

  /// Resolves a relative archive path to an absolute path and rejects existing
  /// symlinks anywhere along the archive path.
  String absolutePathFor(String relativePath) {
    final String absolute = resolveArchivePath(rootPath, relativePath);
    _ensureNoLinkEscape(absolute);
    return absolute;
  }

  void _ensureNoLinkEscape(String absolute) {
    final String relative = p.relative(absolute, from: rootPath);
    String current = rootPath;
    for (final String segment in p.split(relative)) {
      current = p.join(current, segment);
      if (Link(current).existsSync()) {
        throw ArgumentError('Symbolic links are not allowed in archive paths');
      }
    }
  }

  Future<String> allocateRelativePath(String extension, {DateTime? now}) async {
    final int ts = (now ?? DateTime.now().toUtc()).microsecondsSinceEpoch;
    final Random random = Random();
    for (int attempt = 0; attempt < 32; attempt++) {
      final String token =
          random.nextInt(1 << 30).toRadixString(16).padLeft(8, '0');
      final String suffix = attempt == 0 ? '' : '_$attempt';
      final String relative =
          '$archiveImagesDirectory/${ts}_$token$suffix.$extension';
      final String absolute = p.join(rootPath, relative);
      if (!File(absolute).existsSync() && !File('$absolute.tmp').existsSync()) {
        return toPosixRelativePath(relative);
      }
    }
    throw ArchiveStorageException('name_allocation_failed');
  }

  /// Writes [bytes] to a temporary file in the same directory, verifies the
  /// complete length, then atomically renames it to the final path.
  Future<int> writeArchiveCopy({
    required String relativePath,
    required Uint8List bytes,
  }) async {
    final String absolute = absolutePathFor(relativePath);
    if (!p.isWithin(imagesDirectory, absolute)) {
      throw ArchiveStorageException('invalid_archive_location');
    }
    final File destination = File(absolute);
    final File temp = File('$absolute.tmp');
    try {
      await destination.parent.create(recursive: true);
      if (await destination.exists()) {
        throw ArchiveStorageException('path_exists');
      }
      await temp.writeAsBytes(bytes, flush: true);
      final int written = await temp.length();
      if (written != bytes.length || written == 0) {
        throw ArchiveStorageException('copy_incomplete');
      }
      await temp.rename(absolute);
      return written;
    } on FileSystemException catch (error) {
      await _tryDelete(temp);
      await _tryDelete(destination);
      throw ArchiveStorageException(
        _isStorageFull(error) ? 'storage_full' : 'copy_failed',
        storageFull: _isStorageFull(error),
      );
    } catch (_) {
      await _tryDelete(temp);
      await _tryDelete(destination);
      rethrow;
    }
  }

  bool _isStorageFull(FileSystemException error) {
    final OSError? os = error.osError;
    if (os != null) {
      if (os.errorCode == 28) return true; // ENOSPC
      final String lower = os.message.toLowerCase();
      if (lower.contains('no space') || lower.contains('disk full')) {
        return true;
      }
    }
    return error.message.toLowerCase().contains('no space');
  }

  Future<void> deleteArchiveFile(String relativePath) async {
    final String absolute = absolutePathFor(relativePath);
    if (!p.isWithin(imagesDirectory, absolute)) {
      throw ArgumentError('Refusing to delete outside the image archive');
    }
    await _tryDelete(File('$absolute.tmp'));
    final File file = File(absolute);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> _tryDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort cleanup; startup reconciliation reports remaining files.
    }
  }

  Future<bool> exists(String relativePath) async {
    final String absolute = absolutePathFor(relativePath);
    return File(absolute).exists();
  }

  /// Synchronous existence check for UI state where a missing file should
  /// display a fallback without delaying the first frame.
  bool existsSync(String relativePath) {
    final String absolute = absolutePathFor(relativePath);
    return File(absolute).existsSync();
  }

  Future<Uint8List> readArchiveBytes(String relativePath) async {
    final String absolute = absolutePathFor(relativePath);
    if (!p.isWithin(imagesDirectory, absolute)) {
      throw ArgumentError('Refusing to read outside the image archive');
    }
    return File(absolute).readAsBytes();
  }

  Future<int> usageBytes() async {
    final Directory dir = Directory(imagesDirectory);
    if (!await dir.exists()) return 0;
    int total = 0;
    await for (final FileSystemEntity entity in dir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (_) {
          // Ignore files that disappear while measuring.
        }
      }
    }
    return total;
  }

  Future<int> cleanupTempFiles() async {
    final Directory dir = Directory(imagesDirectory);
    if (!await dir.exists()) return 0;
    int removed = 0;
    await for (final FileSystemEntity entity in dir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File && entity.path.endsWith('.tmp')) {
        try {
          await entity.delete();
          removed++;
        } catch (_) {
          // Leave for next reconciliation.
        }
      }
    }
    return removed;
  }

  /// Lists files under `images/` as archive-relative POSIX paths. Temp files
  /// are excluded.
  Future<List<String>> listRelativeFiles() async {
    final Directory dir = Directory(imagesDirectory);
    if (!await dir.exists()) return const <String>[];
    final List<String> files = <String>[];
    await for (final FileSystemEntity entity in dir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File && !entity.path.endsWith('.tmp')) {
        files.add(
          toPosixRelativePath(p.relative(entity.path, from: rootPath)),
        );
      }
    }
    files.sort();
    return files;
  }
}
