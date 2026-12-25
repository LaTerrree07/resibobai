# M21-A — Simplify built-in categories — Test report

Date: 2026-12-25
Status: Host verified. Device checks PENDING DEVICE QA.

## Scope
- Keep eight built-in categories: Chats (1), Receipts (2), Work & Study (3),
  Notes (4), Gaming (8), Shopping (9), Social Media (11), Others (6).
- Remove Inspiration (12), Memes (5), Food & Drinks (10) and Places & Travel
  (7) by their stable built-in IDs.
- Schema v9 migration: move all screenshots in removed categories (any
  lifecycle state) to Others (6) with `category_source = 'manual'`, then
  delete only the four built-in rows (`id IN (5,7,10,12) AND is_builtin = 1`),
  then renumber retained built-in sort order. Runs inside the `onUpgrade`
  transaction; retained IDs, custom categories, image paths, filenames,
  display names, OCR text, notes, tags and favorites are untouched.
- Remove automatic categorization rules for the removed categories from both
  the bundled asset and `04_Architecture_and_Database/KEYWORD_DICTIONARY.json`.
- Existing screenshots in other categories are not recategorized.
- Removed names can be created again as custom categories (IDs >= 100).

## Host checks executed (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 202 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (exit 0) |

## Test changes
- Added `test/m21a_test.dart` (3 tests): schema v9 and dictionary rules only
  for retained categories; removed names can be recreated only as custom
  categories; removed IDs are absent and custom category deletion still moves
  rows to Others with metadata kept.
- Updated `test/m14b_test.dart` to the eight approved categories, retained
  rules and removed-rule fallback; updated `test/categorizer_test.dart`,
  `test/library_test.dart`, `test/search_test.dart`,
  `test/m20_host_qa_test.dart`, and the synthetic fixture manifest
  (`meme_*` now expect Others because no Memes rule remains).

## Migration verification
- Migration SQL (`_migrateSimplifyCategories`) was reviewed only on the host.
- In-memory repository tests do not execute SQLite. Native SQLite v8→v9
  migration, fresh v9 creation and foreign-key integrity are PENDING DEVICE
  QA.

## Pending device checks
Install the debug APK as an update over v8 data and confirm: no crash, eight
categories shown, screenshots from removed categories appear in Others, all
screenshot metadata preserved, custom categories preserved, removed names can
be recreated as custom categories.
