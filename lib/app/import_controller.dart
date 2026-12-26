import 'package:flutter/foundation.dart';

import '../core/constants/app_strings.dart';
import '../data/models/import_models.dart';
import '../data/services/import_service.dart';

/// View model for picking and importing screenshots. Exposes real observed
/// progress counts only; no simulated percentage.
class ImportController extends ChangeNotifier {
  ImportController({required this.service, this.onImported});

  final ImportService service;

  /// Called after at least one record becomes ready (used to start the OCR
  /// queue in M07).
  final Future<void> Function()? onImported;

  bool _importing = false;
  ImportSummary? _summary;
  String? _errorMessage;
  int _saved = 0;
  int _failed = 0;
  String? _currentName;

  bool get importing => _importing;
  ImportSummary? get summary => _summary;
  String? get errorMessage => _errorMessage;
  int get saved => _saved;
  int get failed => _failed;
  String? get currentName => _currentName;
  bool get cancelled =>
      !_importing && _summary == null && _errorMessage == null;

  void reset() {
    _importing = false;
    _summary = null;
    _errorMessage = null;
    _saved = 0;
    _failed = 0;
    _currentName = null;
    notifyListeners();
  }

  /// Opens the system picker and imports. Returns null on cancellation.
  /// When [folderId] is set, new screenshots go into that folder; otherwise
  /// they stay Unfiled.
  Future<ImportSummary?> importFromPicker({int? folderId}) async {
    _importing = true;
    _summary = null;
    _errorMessage = null;
    _saved = 0;
    _failed = 0;
    _currentName = null;
    notifyListeners();
    try {
      final ImportSummary? summary = await service.pickAndImport(
        folderId: folderId,
        onProgress: (int saved, int failed, String currentName) {
          _saved = saved;
          _failed = failed;
          _currentName = currentName;
          notifyListeners();
        },
      );
      _importing = false;
      _summary = summary;
      notifyListeners();
      if (summary != null && summary.saved > 0) {
        await onImported?.call();
      }
      return summary;
    } catch (_) {
      _importing = false;
      _errorMessage = AppStrings.genericError;
      notifyListeners();
      return null;
    }
  }

  /// Handles an Android lost picker result on startup. Returns the summary
  /// when images were recovered.
  Future<ImportSummary?> recoverLostData() async {
    try {
      final ImportSummary? summary = await service.recoverLost(
        onProgress: (int saved, int failed, String currentName) {
          _saved = saved;
          _failed = failed;
          _currentName = currentName;
          notifyListeners();
        },
      );
      if (summary != null) {
        _summary = summary;
        notifyListeners();
        if (summary.saved > 0) {
          await onImported?.call();
        }
      }
      return summary;
    } catch (_) {
      return null;
    }
  }
}
