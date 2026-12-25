/// Virtual folder row from the `folders` table. Folders are SQLite rows only;
/// image files never move when folders change.
class Folder {
  const Folder({
    required this.id,
    this.parentId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;

  /// Null for a top-level folder.
  final int? parentId;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isRoot => parentId == null;

  @override
  bool operator ==(Object other) =>
      other is Folder &&
      other.id == id &&
      other.parentId == parentId &&
      other.name == name &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, parentId, name, createdAt, updatedAt);
}

/// Direct and recursive folder counts. Screenshot counts include ready
/// screenshots only so they match the visible archive.
class FolderCounts {
  const FolderCounts({
    required this.folderId,
    required this.directScreenshots,
    required this.recursiveScreenshots,
    required this.directSubfolders,
    required this.recursiveSubfolders,
  });

  final int folderId;

  /// Ready screenshots assigned directly to this folder.
  final int directScreenshots;

  /// Ready screenshots in this folder or any descendant folder.
  final int recursiveScreenshots;

  /// Immediate child folders.
  final int directSubfolders;

  /// All descendant folders at every depth.
  final int recursiveSubfolders;

  @override
  bool operator ==(Object other) =>
      other is FolderCounts &&
      other.folderId == folderId &&
      other.directScreenshots == directScreenshots &&
      other.recursiveScreenshots == recursiveScreenshots &&
      other.directSubfolders == directSubfolders &&
      other.recursiveSubfolders == recursiveSubfolders;

  @override
  int get hashCode => Object.hash(
    folderId,
    directScreenshots,
    recursiveScreenshots,
    directSubfolders,
    recursiveSubfolders,
  );
}

/// Result of a safe folder deletion.
class FolderDeleteResult {
  const FolderDeleteResult({
    required this.movedScreenshots,
    required this.movedSubfolders,
    required this.destinationParentId,
  });

  /// Directly contained screenshots moved to the parent or Unfiled.
  final int movedScreenshots;

  /// Direct subfolders moved to the parent or root.
  final int movedSubfolders;

  /// Parent folder after deletion; null when the deleted folder was top-level.
  final int? destinationParentId;
}

/// Thrown before any data change when deleting or moving a folder would put
/// two sibling folders with the same normalized name under one parent.
class FolderConflictException implements Exception {
  const FolderConflictException(this.conflictingNames);

  final List<String> conflictingNames;

  @override
  String toString() =>
      'Folder name conflict: ${conflictingNames.join(', ')}';
}
