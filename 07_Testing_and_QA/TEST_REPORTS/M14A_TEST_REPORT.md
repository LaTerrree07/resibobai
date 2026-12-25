# M14-A — Screenshot display names test report

Date: 2026-12-25
Commit gate: implemented and committed on `develop` after the verified M13 checkpoint (`c5d7737`).

## Changes
- Schema version 2 (additive): `screenshots.display_name TEXT` and
  `search_display_name TEXT NOT NULL DEFAULT ''`. `onCreate` and `onUpgrade`
  both produce this schema; v1 rows default to no custom name. No data reset.
- `Screenshot`: nullable `displayName`, normalized `searchDisplayName`,
  `displayTitle` fallback to `originalFilename`.
- `ScreenshotRepository.updateDisplayName(id, name, updatedAt)` trims,
  stores null for empty (reset), and updates the normalized field atomically.
  Search adds `instr(search_display_name, ?) > 0`; original filename and OCR
  search are unchanged.
- Details: title shows the display name or filename; accessible edit button
  "Rename screenshot" opens a dialog prefilled with the current name. Save,
  Cancel, and "Reset to original" when a custom name exists. Validation:
  trimmed, 1–100 Unicode code points, no control characters, no blank names;
  duplicates allowed. Failure keeps the dialog, input and previous name.
  Snackbar "Name saved." on success only. Image path, bytes and filename are
  not changed.
- Home, Library and Search cards use `displayTitle`. Search results from a
  name or filename match show a labelled snippet ("Name match" /
  "File name match"); OCR snippets stay unlabelled.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" 126 tests (123 + 3 new in `test/m14a_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0, APK built |
| Device install/migration | `adb install -r` on `22101320G` Android 14, cold launch | Success, launch ok, `firstInstallTime` unchanged, Home showed 5 original screenshots with all text recognized, no FATAL/Flutter/SQLite errors in logcat |

New tests cover: validation (blank, 100/101 characters, control characters,
Unicode), trim, rename/search/reset, unchanged original filename/path/text,
Details rename dialog (invalid input, save, reset, bytes unchanged).

## Device checks NOT PERFORMED
Renaming, searching the new name, and resetting on the physical device were
not performed (host widget tests cover them). Real v1→v2 migration was
executed on the device DB; archive count and launch succeeded.

## Limitations
Dart `toLowerCase()` normalization is used, not full Unicode case folding.
Display names are labels only; archive files are not renamed.
