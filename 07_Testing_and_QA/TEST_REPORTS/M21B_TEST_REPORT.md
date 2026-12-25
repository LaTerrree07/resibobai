# M21-B — Nested virtual folder architecture — Test report

Date: 2026-12-25
Status: Host verified (including real SQLite on the host through FFI). Device
checks PENDING DEVICE QA.

## Schema v10
- New `folders` table: `id INTEGER PRIMARY KEY AUTOINCREMENT`, nullable
  self-referencing `parent_id REFERENCES folders(id) ON DELETE SET NULL`,
  `name TEXT NOT NULL`, `name_key TEXT NOT NULL`, `created_at`, `updated_at`.
- New nullable `screenshots.folder_id REFERENCES folders(id) ON DELETE SET NULL`.
  Existing rows migrate to `NULL` (Unfiled).
- Indexes: unique sibling name index
  `folders(COALESCE(parent_id, 0), name_key)` (covers root and nested folders),
  `folders(parent_id)`, `screenshots(folder_id)`.
- Upgrade v9→v10 creates the table and indexes and adds the column without
  resetting data. Fresh v10 creation includes the same schema.
- Application rules: folder names trimmed, 1–50 characters, control characters
  rejected, case-insensitive sibling uniqueness, maximum five levels, no
  circular relationships, transactional hierarchy changes, destination
  conflict detection before movement/deletion.

## Repository operations added
createFolder, renameFolder, childFolders, allFolders, folderPath (ancestry and
breadcrumb), moveFolder, folderMoveConflicts, folderDeleteConflicts,
deleteFolder, moveScreenshotToFolder, removeScreenshotFromFolder,
moveScreenshotsToFolder, folderCounts (direct and recursive screenshots and
subfolders), folderSubtreeIds, unfiledCount. Folder-scoped parameters were
added to ready/count/search queries: `folderId`, `unfiledOnly`,
`includeDescendantFolders`, combined with category, favorite, tag, date and
keyword filters.

## Safety rules verified
- Deleting a folder moves direct screenshots and direct subfolders to its
  parent; a top-level folder moves them to Unfiled/root. Deeper descendants,
  screenshots, metadata and files are preserved. Destination conflicts throw
  before any change. Folders are never silently merged.
- Moving a folder rejects self/descendant moves, depth overflow and destination
  name conflicts before any change.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 211 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (exit 0) |

## Actual SQLite tests on the host
A dev-only dependency, `sqflite_common_ffi` (added under dev_dependencies;
not in the app runtime), runs `ResiboDatabase` against real SQLite on the host
in `test/m21b_test.dart`:
- Fresh v10 install: folders table, `folder_id` column, indexes, foreign-key
  rejection, folder counts, scoped SQL queries and safe folder deletion.
- Upgrade from a handwritten real v9 database: existing screenshot, custom
  category, favorite, note, OCR text, tag link and settings survive; folder
  assignment works; reopen keeps data; `PRAGMA foreign_key_check` is empty.
- In-memory repository tests cover folder validation, duplicates, depth,
  cycles, conflicts, deletion, batch moves and counts. They are separate from
  the SQLite tests and are not described as SQLite execution.

## Pending device checks
Install the debug APK over existing v8/v9 data and confirm the native SQLite
upgrade to v10, folder table/FK integrity, and later folder UI checks listed
in `FINAL_DEVICE_QA_CHECKLIST.md`.
