# M04 — Database foundation test report

Date: 2026-12-24
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/data/services/resibo_database.dart`: SQLite schema v1 for
  `resibobai.db` via sqflite. Enables `PRAGMA foreign_keys = ON` in
  `onConfigure`; versioned migration hook with no destructive reset.
- Tables match `DATABASE_SCHEMA.md`:
  - `screenshots`: exact columns and CHECK constraints for category source,
    OCR status, attempts >= 0, file size >= 0 and lifecycle status, plus
    `image_path UNIQUE`, FK `category_id REFERENCES categories(id)`.
  - Derived `search_filename TEXT NOT NULL DEFAULT ''` column added in fresh
    v1 (documented refinement) so filename search uses bound `instr` on a
    Dart-normalized value; original filename stays intact.
  - `categories`: seeded stable IDs 1 Chats, 2 Receipts, 3 Work & Study,
    4 Notes, 5 Memes, 6 Others.
  - `app_settings`: seeded `theme_mode=system`,
    `onboarding_completed=false`, `library_view_mode=grid`,
    `library_sort_order=newest_first`.
  - Indexes on `category_id`, `imported_at`, `ocr_status`.
- Repository methods: creating/committing/cancelling imports; ready browsing
  with lightweight projection excluding OCR text; category-filtered counts;
  literal bound `instr` search on normalized OCR and filename separately;
  OCR state transitions (`claimForOcr`, `completeOcr` with conditional
  automatic category update inside a transaction, `completeOcrNoText` with
  Others fallback, `markOcrFailed` preserving previous text,
  `requeueFailedOcr`, `resetInterruptedOcr`); manual category override;
  `markDeleting`/`removeRecord`; UTC milliseconds storage; relative paths.
- `ResiboDatabase` also implements settings storage; `main.dart` now opens
  SQLite and loads persisted settings. Temporary M03 session store removed.
- Host tests use `FakeScreenshotRepository`/`FakeSettingsRepository`; no
  production in-memory database is used.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" 29 tests, exit 0. Adds normalization tests, onboarding persistence across simulated restart, theme choice persistence and restore, settings defaults/invalid values. |
| Debug build | `flutter build apk --debug` | `√ Built build\app\outputs\flutter-apk\app-debug.apk` exit 0 |

## Physical-device / integration checks — NOT PERFORMED

- Real sqflite database open, schema creation, constraint enforcement, seed
  rows, CRUD/OCR/search queries and migration safety on Android: NOT
  PERFORMED (no physical device; sqflite has no host implementation and no
  unapproved ffi package was added).
- Verify persisted onboarding/theme/list/sort across real app restarts on
  device: NOT PERFORMED.

## Notes

- SQL and OCR conditional updates are mirrored by the test fake; real DB
  integration evidence remains pending device.
