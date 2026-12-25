# M21-D — Complete folder integration — Test report

Date: 2026-12-25
Status: Host verified (widget and in-memory repository tests). Device checks
PENDING DEVICE QA. UI was not viewed on a physical device or emulator.

## Files changed or added
- `lib/data/repositories/screenshot_repository.dart`: `createImporting` accepts
  optional `folderId`.
- `lib/data/services/resibo_database.dart`: `createImporting` verifies the
  folder row inside the same transaction and writes `folder_id`; unknown
  folders throw before any insert.
- `lib/data/services/import_service.dart`: `pickAndImport`, `importPicked` and
  `_importOne` carry an optional `folderId`; duplicate detection and rollback
  are unchanged. Lost-data recovery and global imports stay Unfiled.
- `lib/app/import_controller.dart`, `lib/ui/import/import_progress_screen.dart`,
  `lib/app/app_shell.dart`: import destination flows from the Library location
  to the import screen. Home and global Library imports default to Unfiled.
- `lib/data/services/batch_actions_service.dart`: `moveToFolder` deduplicates
  IDs, enforces the 50-item limit, uses the single repository transaction and
  then verifies each record is ready and has the requested `folderId`.
- `lib/ui/library/library_screen.dart`: optional `onImportInto`; header and
  empty-state import use the open folder when in Folders view (Unfiled at root
  or Unfiled view); selection bar gains “Move to folder” with the nested folder
  picker (root = Unfiled).
- `lib/app/search_view_model.dart`: folder list, folder scope filter,
  include-subfolders option, folder path helper, folder scope in
  `hasActiveFilters` and `clearAllFilters`, stale deleted-folder reset, and
  folder parameters on all ready/count/search queries including pagination.
- `lib/ui/search/search_screen.dart`: “All folders” filter chip with folder
  scope sheet (flat paths), “Include subfolders” chip when a folder is
  selected, and folder path (or Unfiled) in each result card.
- `lib/core/constants/app_strings.dart`: folder scope and batch move strings.
- `test/support/fake_repository.dart`, `test/search_test.dart`: mirror the
  `createImporting(folderId)` contract.
- `test/m21d_test.dart`: 8 tests.

## Behaviour verified on host
- Import into the open folder assigns the new screenshot to that folder;
  global imports stay Unfiled; duplicate bytes are still skipped and the
  existing record keeps its folder; OCR-ready metadata and content hash are
  written.
- Unknown folder import insert fails without creating a row.
- Library widget flow: global import creates an Unfiled record; importing while
  inside a folder creates a record in that folder and the folder view shows it.
- Batch move to a folder and back to Unfiled reports accurate success/failure
  counts, rejects more than 50 items before changes, and changes nothing when
  the destination is invalid.
- Selection bar widget flow moves two items into a folder and one item to
  Unfiled with accurate snackbar messages.
- Search spans all folders by default; folder scope shows direct items only;
  “Include subfolders” adds descendants; folder scope combines with category,
  favorites, tag and date filters; Clear filters resets folder scope and
  subfolder option; deleted folder scope resets safely; 30-record pagination
  returns all 37 scoped results across two pages.
- Search screen folder chip opens the scope sheet, filters results, toggles
  include subfolders, and result cards show folder paths (“Work > Receipts”).
- 320 dp width at 2x text stays usable (the folder path label in result cards
  is a plain text item so it cannot overflow).

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 225 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,346,868 bytes, exit 0) |

## Notes and limitations
- Widget tests use the in-memory `FakeScreenshotRepository`; they are not
  native Android SQLite or device UI proof.
- Importing from inside a folder applies to the Library Folders view. Details
  and batch move use the existing folder picker.

## Pending device checks
Install the debug APK over existing v10 data and confirm on the physical
phone: native SQLite import with `folder_id`, import inside a folder, batch
move to folder and Unfiled, folder-scoped search with include subfolders,
combined filters, folder path labels, TalkBack labels, 2x font and
Light/Dark/System rendering. Add these to the final device QA checklist in M22.
