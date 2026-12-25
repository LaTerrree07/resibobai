enum ImportFailureCode {
  readFailed,
  unsupportedFormat,
  unreadableImage,
  storageFull,
  copyFailed,
  commitFailed,
}

class ImportItemResult {
  const ImportItemResult.success({
    required this.originalFilename,
    required int this.id,
  }) : failure = null,
       duplicateOfId = null,
       _duplicate = false;

  const ImportItemResult.failure({
    required this.originalFilename,
    required ImportFailureCode this.failure,
  }) : id = null,
       duplicateOfId = null,
       _duplicate = false;

  const ImportItemResult.duplicate({
    required this.originalFilename,
    required int existingId,
  }) : id = null,
       failure = null,
       duplicateOfId = existingId,
       _duplicate = true;

  final String originalFilename;
  final int? id;
  final ImportFailureCode? failure;

  /// Existing ready record with identical bytes when this item was skipped.
  final int? duplicateOfId;
  final bool _duplicate;

  bool get succeeded => failure == null && id != null;
  bool get isDuplicate => _duplicate;
}

class ImportSummary {
  const ImportSummary({
    required this.saved,
    required this.failed,
    required this.items,
  });

  final int saved;
  final int failed;
  final List<ImportItemResult> items;

  /// Items skipped because identical bytes already exist in the archive.
  int get duplicates =>
      items.where((ImportItemResult r) => r.isDuplicate).length;

  int get total => saved + failed + duplicates;
  bool get hasFailures => failed > 0;
}
