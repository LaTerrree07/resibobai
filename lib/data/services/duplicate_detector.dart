import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models/screenshot.dart';
import '../repositories/screenshot_repository.dart';
import 'archive_storage_service.dart';

/// Exact duplicate detection support: streamed SHA-256 hashing of managed
/// image files (bounded chunks, no unbounded reads), byte-for-byte
/// verification and bounded backfill of hashes for legacy ready records.
class DuplicateDetector {
  DuplicateDetector({required this.repository, required this.storage});

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;

  static const int _chunkSize = 64 * 1024;

  /// Streams SHA-256 over the given bytes in bounded chunks.
  String hashBytesStreamed(Uint8List bytes) {
    final _HashCollector collector = _HashCollector();
    final ByteConversionSink input = sha256.startChunkedConversion(collector);
    for (int offset = 0; offset < bytes.length; offset += _chunkSize) {
      final int end = offset + _chunkSize < bytes.length
          ? offset + _chunkSize
          : bytes.length;
      input.add(Uint8List.sublistView(bytes, offset, end));
    }
    input.close();
    return collector.value!.toString();
  }

  /// Streams SHA-256 of a managed archive file. Returns null when the file is
  /// missing or unreadable.
  Future<String?> hashManagedFile(String relativePath) async {
    try {
      final File file = File(storage.absolutePathFor(relativePath));
      if (!await file.exists()) return null;
      final _HashCollector collector = _HashCollector();
      final ByteConversionSink input = sha256.startChunkedConversion(collector);
      await for (final List<int> chunk in file.openRead()) {
        input.add(chunk);
      }
      input.close();
      return collector.value?.toString();
    } catch (_) {
      return null;
    }
  }

  /// Finds a ready record whose managed archive file is byte-for-byte equal
  /// to [bytes]. Candidates share the byte size; a stored hash that differs is
  /// skipped. Missing or unreadable legacy files are never treated as
  /// duplicates (detection for that candidate is not claimed).
  Future<Screenshot?> findDuplicate({
    required Uint8List bytes,
    required String sha256Hex,
  }) async {
    final List<Screenshot> candidates = await repository.readyBySize(
      bytes.length,
    );
    for (final Screenshot candidate in candidates) {
      final String? stored = candidate.contentSha256;
      if (stored != null && stored.toLowerCase() != sha256Hex.toLowerCase()) {
        continue;
      }
      try {
        final File file = File(storage.absolutePathFor(candidate.imagePath));
        if (!await file.exists()) continue;
        if (await _bytesEqualFile(bytes, file)) {
          return candidate;
        }
      } catch (_) {
        // Unreadable candidate: do not claim it as a duplicate.
        continue;
      }
    }
    return null;
  }

  Future<bool> _bytesEqualFile(Uint8List bytes, File file) async {
    int offset = 0;
    try {
      await for (final List<int> chunk in file.openRead()) {
        if (offset + chunk.length > bytes.length) return false;
        for (int i = 0; i < chunk.length; i++) {
          if (bytes[offset + i] != chunk[i]) return false;
        }
        offset += chunk.length;
      }
    } catch (_) {
      return false;
    }
    return offset == bytes.length;
  }

  /// Hashes up to [limit] legacy ready rows that still have no content hash.
  /// Returns the number of rows hashed. Missing files stay null and are
  /// skipped; a later pass can retry them without touching hashed rows.
  Future<int> backfillChunk({int limit = 25}) async {
    final List<Screenshot> rows = await repository.screenshotsMissingHash(
      limit: limit,
    );
    int hashed = 0;
    for (final Screenshot row in rows) {
      final String? digest = await hashManagedFile(row.imagePath);
      if (digest == null) continue;
      try {
        await repository.setContentSha256(row.id, digest);
        hashed++;
      } catch (_) {
        // Leave null; resumable on the next pass.
      }
    }
    return hashed;
  }
}

class _HashCollector implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

/// Runs bounded foreground backfill chunks until no more legacy rows can be
/// hashed in a pass. Missing files stay unhashed and stop the pass to avoid a
/// busy loop.
class HashBackfillService {
  HashBackfillService({
    required this.repository,
    required this.storage,
    this.chunkSize = 25,
  }) : detector = DuplicateDetector(repository: repository, storage: storage);

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;
  final DuplicateDetector detector;
  final int chunkSize;

  Future<int> run() async {
    int total = 0;
    while (true) {
      final int hashed = await detector.backfillChunk(limit: chunkSize);
      total += hashed;
      if (hashed == 0) break;
    }
    return total;
  }
}
