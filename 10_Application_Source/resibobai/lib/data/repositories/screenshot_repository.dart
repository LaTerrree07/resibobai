import 'package:flutter/foundation.dart' hide Category;

import '../models/app_enums.dart';
import '../models/folder_models.dart';
import '../models/screenshot.dart';
import '../models/settings_models.dart';
import '../models/tag.dart';

/// Authoritative archive repository. Production implementation is
/// SQLite-backed; tests inject fakes.
abstract interface class ScreenshotRepository implements Listenable {
  Future<List<Category>> categories();

  /// Creates a custom category. Throws on blank, invalid or duplicate
  /// normalized names (including built-in names). Custom IDs start at 100.
  Future<Category> createCategory(String name);

  /// Renames a custom category by stable ID. Built-in categories are protected.
  Future<void> renameCategory(int id, String name);

  /// Deletes a custom category in one transaction. All screenshots in it
  /// (any lifecycle state) move to Others with a manual source; screenshots
  /// are never deleted. Returns the number of moved screenshots.
  Future<int> deleteCategory(int id);

  /// Counts screenshots in a category across all lifecycle states.
  Future<int> countForCategory(int categoryId);

  // -------------------------------------------------------------------------
  // Nested virtual folders. Folder changes only update SQLite metadata; image
  // files never move and screenshot metadata is preserved.
  // -------------------------------------------------------------------------

  /// All folders ordered by name key then id.
  Future<List<Folder>> allFolders();

  /// Direct child folders of [parentId], or root folders when null.
  Future<List<Folder>> childFolders(int? parentId);

  /// Ancestry path from the root folder to [folderId], inclusive. Empty when
  /// the folder does not exist. Used for breadcrumbs and folder paths.
  Future<List<Folder>> folderPath(int folderId);

  /// Creates a folder. Throws on invalid/blank/control-character names,
  /// duplicate sibling names (case-insensitive, including root), missing
  /// parent, or when the new folder would exceed the five-level depth limit.
  Future<Folder> createFolder({
    required String name,
    int? parentId,
    DateTime? now,
  });

  /// Renames a folder by ID. Throws on invalid or duplicate sibling names.
  Future<void> renameFolder(int id, String name, {DateTime? now});

  /// Moves a folder under [newParentId] (null for root) in one transaction.
  /// Rejects moving into itself or a descendant, duplicate destination names
  /// ([FolderConflictException]) and depth overflow. No data changes on error.
  Future<void> moveFolder(int id, int? newParentId, {DateTime? now});

  /// Names of existing sibling folders under [newParentId] that would clash
  /// with this folder's name. Empty when the move has no naming conflict.
  Future<List<String>> folderMoveConflicts(int id, int? newParentId);

  /// Names of direct subfolders that would clash with existing folders at the
  /// destination if this folder were deleted.
  Future<List<String>> folderDeleteConflicts(int id);

  /// Deletes a folder only. Direct screenshots move to the parent folder (or
  /// Unfiled for a top-level folder) and direct subfolders move to the parent
  /// (or root). Deeper descendants are preserved. Throws
  /// [FolderConflictException] before any change when destination naming
  /// conflicts exist. Screenshots and files are never deleted.
  Future<FolderDeleteResult> deleteFolder(int id, {DateTime? now});

  /// Assigns one ready screenshot to a folder (null removes it to Unfiled).
  Future<void> moveScreenshotToFolder(
    int screenshotId,
    int? folderId, {
    DateTime? updatedAt,
  });

  /// Removes one ready screenshot from its folder (Unfiled).
  Future<void> removeScreenshotFromFolder(
    int screenshotId, {
    DateTime? updatedAt,
  });

  /// Assigns many ready screenshots to a folder (null for Unfiled) in one
  /// transaction. Returns the number of updated rows.
  Future<int> moveScreenshotsToFolder(
    List<int> ids,
    int? folderId, {
    DateTime? updatedAt,
  });

  /// Direct and recursive screenshot/subfolder counts for one folder.
  Future<FolderCounts> folderCounts(int folderId);

  /// IDs of a folder and all its descendants, ordered by id.
  Future<List<int>> folderSubtreeIds(int folderId);

  /// Ready screenshots without a folder.
  Future<int> unfiledCount();

  /// All tags ordered by name.
  Future<List<Tag>> tags();

  /// Tags attached to one screenshot, ordered by name.
  Future<List<Tag>> tagsForScreenshot(int screenshotId);

  /// Creates a tag. Throws on invalid or case/whitespace-duplicate names.
  Future<Tag> createTag(String name);

  /// Renames a tag. Throws on invalid or duplicate names.
  Future<void> renameTag(int id, String name);

  /// Deletes a tag and its links only. Screenshots are never deleted.
  /// Returns the number of screenshots the tag was linked to.
  Future<int> deleteTag(int id);

  /// Attaches a tag to a ready screenshot. Idempotent for an existing link.
  /// Throws when the screenshot already has 20 tags.
  Future<void> attachTag(int screenshotId, int tagId);

  /// Removes one tag link from one screenshot. Never deletes the screenshot.
  Future<void> detachTag(int screenshotId, int tagId);

  /// Tags with how many screenshots are linked to each.
  Future<List<TagCount>> tagCounts();

  Future<Screenshot?> getById(int id);

  /// Inserts an `importing` row in a transaction and returns its id. When
  /// [folderId] is set the folder must exist; null leaves the screenshot
  /// Unfiled.
  Future<int> createImporting({
    required String imagePath,
    required String originalFilename,
    required DateTime importedAt,
    int? folderId,
  });

  /// Commits a ready record after the archive copy is complete. Stores the
  /// optional SHA-256 digest of the archived bytes in the same update.
  Future<void> markReady(
    int id,
    int fileSizeBytes,
    DateTime updatedAt, {
    String? contentSha256,
  });

  /// Stores a backfilled SHA-256 digest on a ready record that has none.
  Future<void> setContentSha256(int id, String sha256);

  /// Ready records without a content hash, oldest first, bounded by [limit].
  Future<List<Screenshot>> screenshotsMissingHash({required int limit});

  /// Ready records with exactly [sizeBytes] stored bytes, used as duplicate
  /// candidates. Legacy rows without a hash are included for byte comparison.
  Future<List<Screenshot>> readyBySize(int sizeBytes);

  /// Removes an incomplete importing row after a failed import.
  Future<void> removeIncomplete(int id);

  Future<List<Screenshot>> importingScreenshots();
  Future<List<Screenshot>> deletingScreenshots();

  /// Ready rows for normal browsing. Lightweight projection: text fields are
  /// empty; use [getById] or [searchReady] for text.
  Future<List<Screenshot>> readyScreenshots({
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  });

  Future<int> countReady({
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
  });

  /// Literal substring match on normalized OCR text and normalized filename
  /// separately. Returns full rows for snippet display.
  Future<List<Screenshot>> searchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
    required LibrarySortOrder sort,
    required int limit,
    required int offset,
  });

  Future<int> countSearchReady({
    required String normalizedQuery,
    int? categoryId,
    bool favoritesOnly = false,
    int? tagId,
    int? importedFromMs,
    int? importedToMs,
    int? folderId,
    bool unfiledOnly = false,
    bool includeDescendantFolders = false,
  });

  Future<OcrStatusCounts> ocrStatusCounts();
  Future<List<CategoryCount>> categoryCounts();

  Future<List<Screenshot>> pendingOcr();
  Future<int> resetInterruptedOcr(DateTime updatedAt);
  Future<bool> claimForOcr(int id, DateTime updatedAt);

  /// Commits recognized text and applies the automatic category only when
  /// the record is still ready, still processing, and category is automatic.
  Future<bool> completeOcr({
    required int id,
    required String rawText,
    required String normalizedText,
    required int categoryId,
    required DateTime updatedAt,
  });

  Future<bool> completeOcrNoText({
    required int id,
    required int fallbackCategoryId,
    required DateTime updatedAt,
  });

  /// Marks OCR failed and keeps any previous OCR text/search text intact.
  Future<bool> markOcrFailed({
    required int id,
    required String errorCode,
    required DateTime updatedAt,
  });

  Future<bool> requeueFailedOcr(int id, DateTime updatedAt);

  /// Sets a manual or automatic category on a ready record.
  Future<void> updateCategory(
    int id,
    int categoryId, {
    required bool manual,
    DateTime? updatedAt,
  });

  /// Sets a custom display name (null resets to the original filename).
  Future<void> updateDisplayName(
    int id,
    String? displayName, {
    required DateTime updatedAt,
  });

  /// Sets the favorite flag on a ready record. Idempotent for the same value.
  Future<void> setFavorite(
    int id,
    bool favorite, {
    required DateTime updatedAt,
  });

  /// Sets the favorite flag for many ready records in one transaction.
  /// Returns the number of updated rows.
  Future<int> setFavoriteMany(
    List<int> ids,
    bool favorite, {
    required DateTime updatedAt,
  });

  /// Sets a manual category for many ready records in one transaction.
  /// Returns the number of updated rows.
  Future<int> updateCategoryMany(
    List<int> ids,
    int categoryId, {
    required DateTime updatedAt,
  });

  /// Sets or clears the personal note on a ready record. Empty text clears it.
  /// Note and normalized search field are written in one statement.
  Future<void> updatePersonalNote(
    int id,
    String note, {
    required DateTime updatedAt,
  });

  Future<bool> markDeleting(int id, DateTime updatedAt);
  Future<void> removeRecord(int id);

  Future<int> archiveBytesSum();

  /// All stored relative image paths (any lifecycle), used to report unknown
  /// files without deleting them.
  Future<List<String>> allImagePaths();
}
