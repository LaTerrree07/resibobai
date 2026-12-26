import 'dart:async';

import '../../core/utils/text_normalizer.dart';
import '../models/screenshot.dart';
import '../models/settings_models.dart';
import '../repositories/screenshot_repository.dart';
import 'archive_storage_service.dart';
import 'categorizer.dart';
import 'ocr_engine.dart';

/// Sequential OCR worker. The database pending rows are the durable queue;
/// one job runs at a time while the app is active. No background worker is
/// claimed. Failed rows wait for an explicit retry.
class OcrQueue {
  OcrQueue({
    required this.repository,
    required this.storage,
    required this.engine,
    required this.rules,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ScreenshotRepository repository;
  final ArchiveStorageService storage;
  final OcrEngine engine;
  final CategoryRuleSet rules;
  final DateTime Function() _clock;

  bool _running = false;
  bool _drainRequested = false;
  bool _disposed = false;
  bool _started = false;

  bool get isRunning => _running;

  /// Resets interrupted `processing` rows to `pending`, then drains the queue.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    repository.addListener(_onRepositoryChanged);
    await repository.resetInterruptedOcr(_clock().toUtc());
    requestDrain();
  }

  void _onRepositoryChanged() {
    if (_disposed) return;
    requestDrain();
  }

  /// Requests a drain without blocking the caller. Repeated calls while a
  /// drain is active are coalesced into one follow-up pass.
  void requestDrain() {
    if (_disposed) return;
    if (_running) {
      _drainRequested = true;
      return;
    }
    unawaited(_drain());
  }

  Future<void> _drain() async {
    if (_running || _disposed) return;
    _running = true;
    try {
      do {
        _drainRequested = false;
        while (!_disposed) {
          final List<Screenshot> pending = await repository.pendingOcr();
          if (pending.isEmpty) break;
          bool processedAny = false;
          for (final Screenshot row in pending) {
            if (_disposed) break;
            final bool processed = await _process(row);
            if (processed) {
              processedAny = true;
              break;
            }
          }
          if (!processedAny) break;
        }
      } while (_drainRequested && !_disposed);
    } finally {
      _running = false;
    }
  }

  /// Processes one pending row. Returns true when the row was claimed (so the
  /// caller reloads the pending list), false otherwise.
  Future<bool> _process(Screenshot row) async {
    final DateTime claimedAt = _clock().toUtc();
    final bool claimed = await repository.claimForOcr(row.id, claimedAt);
    if (!claimed || _disposed) return false;
    final String absolutePath;
    try {
      absolutePath = storage.absolutePathFor(row.imagePath);
    } catch (_) {
      await _fail(row.id, 'image_missing');
      return true;
    }
    if (!storage.existsSync(row.imagePath)) {
      await _fail(row.id, 'image_missing');
      return true;
    }
    String rawText;
    try {
      rawText = await engine.recognizeText(absolutePath);
    } catch (_) {
      await _fail(row.id, 'ocr_failed');
      return true;
    }
    if (_disposed) return true;
    final DateTime completedAt = _clock().toUtc();
    if (rawText.trim().isEmpty) {
      await repository.completeOcrNoText(
        id: row.id,
        fallbackCategoryId: Category.othersId,
        updatedAt: completedAt,
      );
      return true;
    }
    final String normalized = normalizeText(rawText);
    final CategoryMatchResult match = rules.categorize(normalized);
    await repository.completeOcr(
      id: row.id,
      rawText: rawText,
      normalizedText: normalized,
      categoryId: match.categoryId,
      updatedAt: completedAt,
    );
    return true;
  }

  Future<void> _fail(int id, String errorCode) async {
    if (_disposed) return;
    await repository.markOcrFailed(
      id: id,
      errorCode: errorCode,
      updatedAt: _clock().toUtc(),
    );
  }

  /// Explicit retry for a failed row. Requeues it and drains the queue.
  Future<bool> retry(int id) async {
    if (_disposed) return false;
    final bool requeued = await repository.requeueFailedOcr(
      id,
      _clock().toUtc(),
    );
    if (requeued) requestDrain();
    return requeued;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    repository.removeListener(_onRepositoryChanged);
    try {
      await engine.close();
    } catch (_) {
      // Recognizer cleanup is best effort on shutdown.
    }
  }
}
