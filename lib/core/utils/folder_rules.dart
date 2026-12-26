import 'text_normalizer.dart';

/// Folder name and hierarchy limits for virtual folders.
const int folderNameMaxLength = 50;
const int maxFolderDepth = 5;

final RegExp _folderControlChars = RegExp(r'[\u0000-\u001F\u007F-\u009F]');

String? validateFolderName(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) return 'Enter a folder name.';
  if (trimmed.runes.length > folderNameMaxLength) {
    return 'Use 50 characters or fewer.';
  }
  if (_folderControlChars.hasMatch(trimmed)) {
    return 'Remove control characters.';
  }
  return null;
}

/// Case- and whitespace-normalized key used for sibling folder uniqueness.
String folderNameKeyFor(String name) => normalizeText(name);
