import 'text_normalizer.dart';

/// Validation for user-created category and tag names.
const int categoryNameMaxLength = 40;
const int tagNameMaxLength = 30;

final RegExp _nameControlChars = RegExp(r'[\u0000-\u001F\u007F]');

String? validateCategoryName(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) return 'Enter a category name.';
  if (trimmed.runes.length > categoryNameMaxLength) {
    return 'Use 40 characters or fewer.';
  }
  if (_nameControlChars.hasMatch(trimmed)) return 'Remove control characters.';
  return null;
}

String? validateTagName(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) return 'Enter a tag name.';
  if (trimmed.runes.length > tagNameMaxLength) {
    return 'Use 30 characters or fewer.';
  }
  if (_nameControlChars.hasMatch(trimmed)) return 'Remove control characters.';
  return null;
}

/// Case- and whitespace-normalized key used for category and tag uniqueness.
String nameKeyFor(String name) => normalizeText(name);
