# M11 — QA and optimization report

Date: 2026-12-25
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`
Scope: MVP milestones M00–M11. Release/signing/distribution (M12) is not authorized.

## Host verification summary

| Check | Command | Actual result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" exit 0 |
| Host test suite | `flutter test` | "All tests passed!" 111 tests, exit 0 |
| Android debug build | `flutter build apk --debug` | `build\app\outputs\flutter-apk\app-debug.apk` built, exit 0 |
| Physical device | `adb devices` | No device attached; all device checks NOT PERFORMED |

Test files: `test/accessibility_test.dart`, `categorizer_test.dart`,
`import_test.dart`, `library_test.dart`, `m10_test.dart`,
`m11_accessibility_test.dart`, `ocr_test.dart`, `search_test.dart`,
`settings_test.dart`, `shell_test.dart`, plus `test/support/` fakes.
Host tests use fakes/temporary files only; no personal data.

## Defects found and fixed in M11 (host accessibility pass, 2x system text)

| ID | Area | Finding | Fix | Severity |
|---|---|---|---|---|
| M11-01 | Library, Search | Fixed 48 px chip row height clipped filter chips at 2x system text | Chip rows use intrinsic height with vertical spacing | P2 (accessibility) |
| M11-02 | Search | Header column overflowed vertically (30 px at 2x on a 360x640 dp viewport) because the fixed header plus Expanded body did not fit | Search screen uses one `CustomScrollView` with header sliver and body slivers so everything scrolls | P2 (accessibility) |
| M11-03 | Details | Category row overflowed horizontally (156 px at 2x) because the "Change category" button could not shrink beside the category text | Replaced row with `Wrap` so the button wraps below when needed | P2 (accessibility) |

Regression test `test/m11_accessibility_test.dart` exercises Search (with a
query and result), Library, Details (action labels and delete dialog, canceled)
and Settings at 2x system text and asserts no layout exceptions.

## QA matrix (67 baseline functional cases)

Statuses below are host-test coverage only. Device/manual execution remains
**NOT PERFORMED** (no physical phone, no emulator used). Baseline case rows in
`07_Testing_and_QA/FUNCTIONAL_TEST_CASES.md` stay "Not performed".

| Cases | Area | Host coverage (widget/unit tests) | Device status |
|---|---|---|---|
| APP-001..003 | Onboarding first launch/skip/restart | `shell_test.dart`, `settings_test.dart` (fake settings repository) | NOT PERFORMED |
| APP-004..007 | Tabs, Back, return state, empty state | `shell_test.dart`, `search_test.dart`, `library_test.dart` (widget navigation) | NOT PERFORMED |
| IMP-001..010 | Import single/multi/cancel/corrupt/unsupported/storage/interrupt/delete original/restart/duplicate | `import_test.dart` with fakes and temp files; real picker/storage/DB only on device | NOT PERFORMED |
| OCR-001..010 | Clear text, receipt, chat, Filipino/Bisaya, no text, blurry, offline, interrupt, retry, multiple | `ocr_test.dart` with fake engine and real dictionary; real ML Kit Latin accuracy/offline only on device | NOT PERFORMED |
| CAT-001..010 | Rule categories, Others, ambiguous, repeated terms, manual correction, retry | `categorizer_test.dart` (60 manifest reference texts, boundaries, ties), `ocr_test.dart` (manual wins, retry) | NOT PERFORMED (real OCR -> categories) |
| SRC-001..012 | Keywords, case, substring, reference, filename, filter, no results, clear, literal `%`/`_`, rapid typing, paging, highlight | `search_test.dart` with fake repository (real SQLite `instr` on device pending) | NOT PERFORMED |
| ARC-001..010 | Details, zoom, copy, share, cancel/confirm/check original/missing/interrupt delete, category change | `library_test.dart`, `m10_test.dart` (widget + service on temp files); native viewer zoom/share sheet/share recipient on device pending | NOT PERFORMED |
| SET-001..008 | Theme light/dark/system/restart, grid/list, storage usage, privacy, licenses | `settings_test.dart`, `library_test.dart`, `m10_test.dart` | NOT PERFORMED |

## Performance benchmarks

- 1,000-record and 5,000-record search benchmarks: **NOT PERFORMED**. No
  physical device available and production search uses the device SQLite
  database; host fake-repository tests do not measure real query latency.
  No speed claims are made. FTS remains deferred.
- OCR and thumbnail timing on synthetic fixtures on device: **NOT PERFORMED**.
- No before/after performance numbers exist, so none are reported.

## Privacy and security review

- No cloud OCR, accounts, analytics or ad SDK in the app; dependencies limited
  to approved packages.
- App manifest declares no permissions; debug merged manifest takes
  `INTERNET` and `ACCESS_NETWORK_STATE` from ML Kit libraries only. Release
  manifest was not built or inspected (release deferred).
- ML Kit processes recognition locally; operational metrics from the native
  library are not independently verified. Privacy copy states local processing
  and never claims zero network traffic.
- `allowBackup="false"` with full-backup and data-extraction rules excluding
  app data for cloud backup and device transfer. Real second-device behavior:
  NOT PERFORMED.
- Archive lives in app-private storage, not a separate encrypted vault. Copy
  and share happen only on explicit user action; delete affects only archive
  copy and database row; gallery originals are untouched. No content or file
  names are logged.
- No privacy claims beyond verified implementation were added.

## Accessibility review

- Themes, contrast pairs, 48 dp targets, semantics labels and reduced-motion
  checks are covered by `accessibility_test.dart` (host).
- Large text (2x): three overflow defects found and fixed (M11-01..03); new
  regression test passes at host level.
- Screen reader (TalkBack), large text on a real device, landscape and system
  font extremes: NOT PERFORMED.

## Pending device checks for the owner (physical phone only, no emulator)

1. Fresh install with network off (airplane mode): bundled ML Kit Latin OCR
   recognizes synthetic fixtures without downloading a model.
2. Run `flutter test integration_test -d <DEVICE_ID>` and manual checks from
   `07_Testing_and_QA/FUNCTIONAL_TEST_CASES.md` with synthetic fixtures only.
3. Verify real SQLite persistence, archive storage, startup reconciliation,
   lost-data recovery and low-storage/error paths.
4. Verify native Android photo picker multi-select, permissions prompt-free
   behavior, share sheet delivery, clipboard paste, deletion with gallery
   original untouched, and backup/device-transfer exclusion.
5. Run 1,000 and 5,000-record search timing and OCR/thumbnail timing on the
   phone; inspect release merged manifest before any future release decision.
6. TalkBack, 2x large text, landscape and dark/light/system theme on device.

## Known limitations

- Core features run only while the app is active; no background OCR worker.
- Rule-based categorization is lexical only; OCR results can be inaccurate and
  no accuracy guarantee is claimed.
- Physical device verification, real ML Kit offline behavior, integration
  tests, 1k/5k benchmarks and release manifest inspection remain pending.
- Because device checks are pending, the MVP is **not** release-ready and no
  release, signing or distribution step was performed.
