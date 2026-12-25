import 'text_normalizer.dart';

/// Validation for legacy tag names (tag creation was retired in schema v12).
const int tagNameMaxLength = 30;

final RegExp _nameControlChars = RegExp(r'[\u0000-\u001F\u007F]');

String? validateTagName(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) return 'Enter a tag name.';
  if (trimmed.runes.length > tagNameMaxLength) {
    return 'Use 30 characters or fewer.';
  }
  if (_nameControlChars.hasMatch(trimmed)) return 'Remove control characters.';
  return null;
}

/// Case- and whitespace-normalized key used for legacy tag uniqueness.
String nameKeyFor(String name) => normalizeText(name);
