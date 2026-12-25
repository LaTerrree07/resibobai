# M18 — Exact duplicate detection test report

Date: 2026-12-25
Previous verified checkpoint: M17 `6a8a356` on `origin/develop`.

## Dependency
- Added direct dependency `crypto: ^3.0.8` (`pubspec.yaml`). It was already
  present in `pubspec.lock` as a transitive dependency (resolved 3.0.8, Dart
  team package, BSD-3-Clause, free, no account or network use). Version was
  already compatible with the current Flutter/Dart SDK; `flutter pub get
  --offline` resolved without new downloads. Justification: M18 requires
  SHA-256 content hashing; Dart core has no SHA-256 implementation.

## Database migration (v6 → v7)
- Non-destructive: `ALTER TABLE screenshots ADD COLUMN content_sha256 TEXT`
  (nullable, no default rewrite) and non-unique index
  `idx_screenshots_content_sha256`. Existing rows are preserved and keep a
  null hash until backfill. Fresh installs create the column and index in the
  base schema. Repeated migration is guarded by `CREATE INDEX IF NOT EXISTS`
  and the version gate. No rows are deleted.

## Implementation
- Stocked bytes only: SHA-256 is computed in 64 KB chunks over the validated
  bytes (`DuplicateDetector.hashBytesStreamed`), and file hashing streams
  `File.openRead()` chunks.
- Duplicate check runs before archive path allocation, row creation, file
  copy and OCR, so skipped duplicates add no file and no OCR work.
- Candidate selection: ready rows with the same stored byte size
  (`readyBySize`), skipping stored hashes that differ. Each candidate is
  confirmed by byte-for-byte comparison with the managed archive file, so
  hash collisions and visually similar but byte-different images are not
  treated as duplicates.
- Same-batch duplicates: the first item is committed ready with its hash; the
  second item finds it as a candidate and is skipped.
- Legacy rows without a hash are compared byte-for-byte when their archive
  file is readable. Missing or unreadable candidate files are never treated
  as duplicates and never block an import.
- Backfill: `HashBackfillService.run()` hashes legacy ready rows in bounded
  chunks (25 rows) in the foreground after startup reconciliation. Missing
  files stay null and stop the pass, so there is no busy loop. Hashed rows
  are not selected again. `setContentSha256` only updates rows where
  `content_sha256 IS NULL` and lifecycle is ready, so it never overwrites a
  stored hash and is safe alongside simultaneous imports (SQLite serializes
  writes; import only sees committed ready rows).
- `ImportSummary.duplicates` counts skipped duplicates; they are not counted
  as failed. `failed` excludes duplicates. Import progress results show
  `Duplicates skipped: N` and list skipped filenames when N > 0.
- Import failure paths (copy failure, commit failure) are unchanged and still
  remove incomplete rows and temp files. Interrupted imports are handled by
  the existing startup reconciler: promoted rows have a null hash and are
  picked up by backfill.
- Existing archived duplicates are never deleted.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" — 171 tests (8 new in `test/m18_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0, `build/app/outputs/flutter-apk/app-debug.apk` |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA |

### Test coverage added in `test/m18_test.dart`
- Same bytes, different filenames, same batch → saved 1, duplicates 1, one
  row and one archive file; repeat import skipped.
- Same filename, different bytes → both saved.
- Legacy null-hash candidate matched byte-for-byte → skipped.
- Missing legacy candidate → import proceeds.
- Simulated hash collision (equal stored hash, different file bytes) →
  rejected by byte comparison, import proceeds.
- Backfill hashes legacy file, skips missing file, second pass returns 0.
- Streamed hashing of a 200 KB file equals `sha256.convert` result.
- Import UI shows `Saved: 1 · Failed: 0 · Duplicates skipped: 1` and the
  duplicate section with the skipped filename.

Existing test in `test/import_test.dart` updated because the approved M18
contract supersedes the earlier M05 expectation that identical files create
two independent records ("identical repeats in one batch are skipped as
duplicates").

## PENDING DEVICE QA
- Real photo picker returning duplicate images; performance and memory of
  hashing on the phone; backfill behavior on an existing device database
  upgraded from v6.

## Limitations
- Database migration was not executed against native SQLite on the host
  (no device/emulator; host tests use the in-memory repository fake).
  Migration SQL is covered by review and will be verified on the device in
  final QA.
- Backfill stops at the first pass where no row could be hashed (for example
  only missing files remain), so a missing file is retried on the next app
  start rather than in a tight loop.
