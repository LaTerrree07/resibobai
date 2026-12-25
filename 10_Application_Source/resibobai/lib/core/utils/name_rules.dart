/// Validation for user-supplied display labels (screenshot names and notes).
/// Returns a user-facing error message, or null when valid.
const int displayNameMaxLength = 100;
const int personalNoteMaxLength = 2000;

final RegExp _controlChars = RegExp(r'[\u0000-\u001F\u007F]');

String? validateDisplayName(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) return 'Enter a name.';
  if (trimmed.runes.length > displayNameMaxLength) {
    return 'Use 100 characters or fewer.';
  }
  if (_controlChars.hasMatch(trimmed)) return 'Remove control characters.';
  return null;
}

/// Personal notes keep internal line breaks; only outer whitespace is trimmed.
String normalizePersonalNote(String input) => input.trim();

String? validatePersonalNote(String input) {
  final String trimmed = normalizePersonalNote(input);
  if (trimmed.runes.length > personalNoteMaxLength) {
    return 'Use 2000 characters or fewer.';
  }
  return null;
}
