# M15-B — Searchable personal notes test report

Date: 2026-12-25
Previous verified checkpoint: M15-A `a2fe30f` on `origin/develop`.

## Changes
- Schema version 5 (additive): `screenshots.personal_note TEXT NOT NULL DEFAULT
  ''` and `screenshots.search_note TEXT NOT NULL DEFAULT ''`. v4→v5 uses two
  `ALTER TABLE ADD COLUMN` statements; existing rows default to empty. No
  reset or rewrite.
- `Screenshot.personalNote` / `searchNote` (default empty), repository
  `updatePersonalNote(id, note, updatedAt)` writes note and normalized search
  field in one statement. Outer whitespace is trimmed; internal line breaks are
  kept. Empty note clears both fields. Only ready rows are updated.
- Rule `personalNoteMaxLength = 2000` (Unicode code points) in
  `core/utils/name_rules.dart`.
- Details: separate "Personal note" section after Recognized text with an
  Add note / Edit note button, note card, and a dialog with a multiline field,
  character counter (max 2000), Save note, Cancel, and Remove note with
  confirmation. Success snackbars only on success; failure keeps the dialog
  open with the input.
- Search: includes `search_note` in the OR match and shows a matching note
  snippet labelled "Personal note", never as extracted text. Recognized text
  remains unchanged and copyable.
- Notes are independent of OCR state and category; they work for screenshots
  without readable text and survive OCR retry and category change.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" (140+ tests, new `test/m15b_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA (host-first authorization) |

New tests cover: note normalization and 2000-char limit, save/search/update/
clear, note search with category and favorite filters, no-text screenshot
searchable by note, OCR retry preserving note, and Details add/cancel/save/
remove UI flows. Existing Details tests still pass after moving the note
section below Recognized text.

## PENDING DEVICE QA
- Real v4→v5 SQLite migration and note persistence across app restart.
- Multiline keyboard behavior, character counter at 2x text, TalkBack labels,
  and visual review in light/dark themes.

## Limitations
Host tests use the in-memory repository fake. Notes are never shared or logged
by the app; no cloud sync exists.
