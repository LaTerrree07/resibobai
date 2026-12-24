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
  }) : failure = null;

  const ImportItemResult.failure({
    required this.originalFilename,
    required ImportFailureCode this.failure,
  }) : id = null;

  final String originalFilename;
  final int? id;
  final ImportFailureCode? failure;

  bool get succeeded => failure == null && id != null;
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

  int get total => saved + failed;
  bool get hasFailures => failed > 0;
}
