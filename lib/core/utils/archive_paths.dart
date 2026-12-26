import 'package:path/path.dart' as p;

const String archiveImagesDirectory = 'images';

/// Detects supported image formats from file bytes. PNG and JPEG only.
String? detectImageExtension(List<int> bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'jpg';
  }
  return null;
}

/// Resolves an archive-relative path under [rootPath]. Rejects empty paths,
/// absolute paths, drive letters, `.`/`..` segments, NUL bytes and anything
/// that resolves outside the archive root.
String resolveArchivePath(String rootPath, String relativePath) {
  if (relativePath.isEmpty || relativePath.contains('\u0000')) {
    throw ArgumentError('Invalid archive path');
  }
  final String normalized = relativePath.replaceAll('\\', '/');
  if (normalized.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(normalized)) {
    throw ArgumentError('Absolute paths are not allowed');
  }
  final List<String> segments = normalized.split('/');
  for (final String segment in segments) {
    if (segment.isEmpty || segment == '.' || segment == '..') {
      throw ArgumentError('Path traversal is not allowed');
    }
  }
  final String root = p.normalize(p.absolute(rootPath));
  final String joined = p.normalize(p.joinAll(<String>[root, ...segments]));
  if (!p.isWithin(root, joined)) {
    throw ArgumentError('Path escapes the archive root');
  }
  return joined;
}

/// Converts a relative path to a stable POSIX-style string for database use.
String toPosixRelativePath(String relativePath) =>
    relativePath.replaceAll('\\', '/');
