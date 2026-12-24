# M05 — Local import and storage test report

Date: 2026-12-24
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/core/utils/archive_paths.dart`: PNG/JPEG magic-byte detection and safe
  archive path resolution (rejects empty, absolute, drive-letter, `.`/`..`,
  traversal and root escapes).
- `lib/data/services/archive_storage_service.dart`: private archive under
  app support `archive/images`; unique generated basenames; copy to a
  same-directory `.tmp` file, length verification and atomic rename; rejects
  duplicate destinations, traversal, symlinks and deletion outside `images/`;
  storage-full detection; temp cleanup; usage measurement; relative file list.
- `lib/data/services/image_validator.dart`: readable image decode validation
  via `dart:ui` (rejects corrupt/truncated bytes).
- `lib/data/services/image_picker_service.dart`: native multi-select Photo
  Picker with original quality (no compression/resize) and Android lost-data
  retrieval.
- `lib/data/services/import_service.dart`: sequential import; unsupported or
  unreadable images are rejected without records; creates `importing` row,
  copies, marks ready with actual bytes; rollback deletes temp/final file and
  incomplete row on failure; distinguishes storage-full/copy/read failures;
  duplicate imports create independent records; original source files are
  never modified or deleted; cancellation creates nothing.
- `lib/data/services/startup_reconciler.dart`: validates `importing` rows
  (promotes complete valid files, removes incomplete/corrupt rows and files),
  resumes `deleting` rows, removes stale temp files, reports unknown files
  without deleting them.
- `lib/app/import_controller.dart` and
  `lib/ui/import/import_progress_screen.dart`: real saved/failed progress,
  honest success/partial/storage-error states, failed item list with
  reasons, and actual OCR status counts from the repository. Import opened
  from Home and Library. Lost picker data recovery triggered after first
  frame in the shell.
- Repository interface now extends `Listenable`; SQLite and test fakes
  notify listeners after committed mutations. Added `allImagePaths()`.
- Wiring in `main.dart`: database, archive storage, startup reconciliation,
  picker, import service/controller.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" 47 tests, exit 0 |
| Debug build | `flutter build apk --debug` | Built `app-debug.apk`, exit 0 |

New tests cover: path traversal/absolute rejection, PNG/JPEG detection,
atomic copy/no leftover temp, duplicate destination refusal, delete outside
archive refusal, temp cleanup/usage, cancellation, unsupported/unreadable
files, missing source read failure, real decoder validation, duplicate
imports, copy failure and storage-full rollback, lost-data pipeline, startup
reconciliation (promote/remove/delete/unknown report), and import progress UI
(success/partial/cancel).

## Physical-device checks — NOT PERFORMED

- Real Android Photo Picker multi-select, original-quality copy and
  cancellation: NOT PERFORMED.
- Lost-data recovery after Android activity destruction: NOT PERFORMED.
- Storage-full behavior on device, persisted files after restart and import
  of large real screenshots: NOT PERFORMED.

## Notes

- Import runs while the app is active; no background worker is claimed.
- OCR is not wired yet; progress shows real pending counts until M07.
