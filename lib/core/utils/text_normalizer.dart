/// Consistent Dart-side text normalization for search and classification:
/// lowercase, collapse whitespace runs to a single space, trim. Original text
/// is always preserved separately.
String normalizeText(String input) {
  return input.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Normalized original filename used for filename search. Keeps punctuation
/// and extension so users can search exact filename parts.
String normalizeFilename(String filename) => normalizeText(filename);
