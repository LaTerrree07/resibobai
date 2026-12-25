# M20 — Feature Expansion v1.1 host regression QA report

Date: 2026-12-25
Branch: develop. Previous feature commit: M19-B `6ada3cb`.
Scope: host-only verification under the owner's host-first authorization.
Physical-device checks are NOT PERFORMED / PENDING DEVICE QA.

## 1. Environment
- Windows host, Git Bash; Flutter 3.47.7 / Dart 3.13.5 at `C:/dev/flutter`.
- Working directory `10_Application_Source/resibobai`.
- No emulator, no physical device, no toolchain upgrade, no new dependencies
  added in M20.
- Dependencies (`pubspec.yaml`): flutter, sqflite, image_picker,
  image_picker_android, image_picker_platform_interface, path_provider, path,
  google_mlkit_text_recognition, share_plus, crypto. Only `crypto: ^3.0.8`
  was added during v1.1 (M18); it was already a transitive lock entry
  (Dart team, BSD-3-Clause, free, offline).

## 2. Final commands and actual results
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | No issues found! (ran in 3.1s) |
| Host tests | `flutter test` | All tests passed! — 198 tests |
| Debug build | `flutter build apk --debug` | exit 0, built `build/app/outputs/flutter-apk/app-debug.apk` |
| APK | `ls -l ...app-debug.apk` | 213,266,853 bytes (about 203.4 MiB), debug unsigned-style dev build |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA |

Test files run: accessibility_test, categorizer_test, import_test,
library_test, m10_test, m11_accessibility_test, m13_ui_test, m14a_test,
m14b_test, m15a_test, m15b_test, m16a_test, m16b_test, m17_test, m18_test,
m19a_test, m19b_test, m20_host_qa_test, ocr_test, onboarding_test,
persistence_test, search_test, settings_test, shell_test, theme_test,
widget_test.

## 3. Feature regression matrix (host)
| Feature | Host evidence | Status |
|---|---|---|
| M13 UI modernization, themes, shell | m13_ui_test, theme_test, shell_test, m11_accessibility_test, m20 theme shell build test (Light/Dark/System) | HOST VERIFIED |
| M14-A rename + search/reset | m14a_test, search_test | HOST VERIFIED |
| M14-B expanded built-in categories | m14b_test, categorizer_test | HOST VERIFIED |
| M15-A favorites | m15a_test, m17 batch favorite tests | HOST VERIFIED |
| M15-B personal notes (2,000 limit, search) | m15b_test, search_test, m20 combined search | HOST VERIFIED |
| M16-A custom categories (create/rename/delete→Others, built-in protection) | m16a_test, m17 batch category | HOST VERIFIED |
| M16-B tags (20 cap, 30 chars, search/filter, cascade links) | m16b_test, m20 combined search | HOST VERIFIED |
| M17 multi-select + batch actions | m17_test (selection limit 50, select all, share cap 10 + preflight, serial delete counts, back exit, confirmation) | HOST VERIFIED |
| M18 exact duplicate detection | m18_test (same content/different names, same name/different content, legacy null hash, missing file, simulated collision, backfill, streamed hash, UI counts) | HOST VERIFIED |
| M19-A opt-in search history | m19a_test (default off, toggle clears, dedupe, 20 cap, submit-only, repeat/remove/clear, UI) | HOST VERIFIED |
| M19-B imported-date filters | m19b_test (presets, inclusive end day, validation, combined filters, clear all, UI) | HOST VERIFIED |
| Combined query + category + favorite + tag + date | m20_host_qa_test | HOST VERIFIED |
| OCR queue/retry behavior (mocked engine) | ocr_test | HOST VERIFIED (mock; ML Kit native PENDING DEVICE QA) |
| Storage/journal/reconciliation (real temp files) | import_test, persistence_test, m10_test, ocr_test | HOST VERIFIED (temp files; Android picker/share native PENDING DEVICE QA) |

## 4. Database migration review (final schema v8)
Migrations are incremental and additive in `ResiboDatabase._onUpgrade`:
- v2: add `display_name`, `search_display_name`.
- v3: add category `name_key`, `is_builtin`; backfill keys; unique index;
  add remaining built-in category seeds; throws on unexpected collisions.
- v4: add `is_favorite INTEGER NOT NULL DEFAULT 0 CHECK IN (0,1)`.
- v5: add `personal_note`, `search_note` default `''`.
- v6: create `tags` and `screenshot_tags` with FK cascades on link rows and
  indexes.
- v7: add nullable `content_sha256` and non-unique index.
- v8: create `recent_searches` with unique `query_key` and index; insert
  missing `search_history_enabled='false'` setting with ignore conflict.
Fresh installs create the v8 schema in one batch, including default settings
(`theme_mode=system`, `onboarding_completed=false`, `library_view_mode=grid`,
`library_sort_order=newest_first`, `search_history_enabled=false`), 12
built-in categories, and all indexes.
No migration deletes user rows; no reset/recreate path exists.
Sequential upgrades (v1→v8 and each older version) are guarded by
`oldVersion < N` checks, so direct upgrades from any supported older version
run the same additive steps in order.

IMPORTANT: On this host the native SQLite database was not executed because
no device/emulator is allowed and no host SQLite test dependency is approved.
Migration execution, data preservation on a real database file, fresh
database creation and `PRAGMA foreign_key_check` are NOT PERFORMED and remain
PENDING DEVICE QA. Migration SQL was reviewed only.

## 5. Host benchmarks (actual measurements, in-memory repository)
Command: `flutter test test/m20_host_qa_test.dart --reporter expanded`.
FakeScreenshotRepository (in-memory Dart list scanning), 10 iterations after
one warm-up, timed with Stopwatch on this Windows host. These numbers are NOT
SQLite timings and NOT Android device benchmarks.

| Synthetic records | Ready page (30, newest) avg | Filtered search (query + category + favorite + last 7 days) avg | Filtered count avg |
|---|---|---|---|
| 1,000 | 3.58 ms | 0.44 ms | 0.27 ms |
| 5,000 | 9.69 ms | 0.83 ms | 0.85 ms |

Parameterized SQL uses the existing indexes on `imported_at`, `category_id`,
`ocr_status`, and the new `content_sha256` index; real-device SQLite timing is
PENDING DEVICE QA.

## 6. Code review notes
- Dependencies: no unnecessary packages added; only `crypto` (M18) added and
  justified. No paid, cloud, auth, analytics or network code exists.
- State: simplified MVVM with ChangeNotifier; view models dispose timers and
  listeners; repository notifications guarded by `_disposed`; generation
  tokens prevent stale search results.
- Memory: import reads selected image bytes (existing M05 design) and hashes in
  64 KB chunks; backfill and duplicate candidate hashing stream files in
  chunks. OCR and DB records store text only, never image bytes.
- Rebuilds: Home, Library, Search, Settings and Details listen scoped to their
  view models; Settings storage counts reload on repository notifications.
- Safety: batch actions serialize with a busy flag; share does a preflight
  file check and never partially shares; deletion is archive-only; duplicate
  detection never deletes existing records; search history is off by default
  and cleared when disabled.
- Accessibility: existing semantics and 48dp targets preserved; new chips,
  sheet options, recent-search rows and the settings switch use Material
  controls with labels/tooltips; large-text and TalkBack checks remain device
  QA.

## 7. Known limitations
- All SQLite repository methods, migrations and native Android ports (photo
  picker, ML Kit OCR, clipboard, share sheet, file deletion) are exercised on
  the host only through fakes/mocks or temp-file services.
- Host benchmark numbers come from the in-memory fake, not SQLite.
- On a legacy row whose archive file is missing, duplicate detection cannot
  compare it and leaves it unhashed; this is intentional and never blocks an
  import.

## 8. Commit / push
- Commit: `test(m20): complete host regression verification` (this report),
  files: `test/m20_host_qa_test.dart`, this report, `DEVELOPMENT_PROGRESS.md`.
- Push to `origin/develop` verified after commit.

## 9. Next action
Physical-device QA on the owner's phone using the debug APK, with the manual
checklist in `07_Testing_and_QA/TEST_REPORTS/FINAL_DEVICE_QA_CHECKLIST.md`.
Do not treat host verification as device verification or release approval.
