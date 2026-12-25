# M22 — Organization regression testing — Test report

Date: 2026-12-25
Status: Host verified (widget, in-memory repository and real SQLite FFI tests).
Device checks PENDING DEVICE QA. UI was not viewed on a physical device or
emulator.

## Files changed or added
- `test/m22_test.dart`: 3 regression tests using the existing
  `sqflite_common_ffi` setup plus a widget workflow test.
- `04_Architecture_and_Database/ARCHITECTURE.md`: current v10 architecture,
  folder/folder-integration responsibilities, view models, navigation and test
  architecture.
- `04_Architecture_and_Database/DATABASE_SCHEMA.md`: complete v10 schema
  (screenshots, folders, categories, tags, settings, recent searches),
  indexes, foreign keys and the v1→v10 migration history.
- `04_Architecture_and_Database/CATEGORIZATION_RULES.md`: retained eight
  categories, removed-category migration and custom-category status.
- `04_Architecture_and_Database/SEARCH_ENGINE.md`: folder scope, include
  subfolders, combined filters, path labels and reset behavior.
- `07_Testing_and_QA/TEST_REPORTS/FINAL_DEVICE_QA_CHECKLIST.md`: updated to
  v1.2/schema v10; adds M21–M22 folder, import, batch move, search, migration
  and accessibility checks while keeping the M13–M20 checks.

## Regression coverage verified on host
- Real SQLite sequential **v1→v10** upgrade: legacy schema with removed
  categories (5 Memes, 7 Places & Travel, 10 Food & Drinks, 12 Inspiration),
  retained categories, a custom category, settings and six screenshots.
  Verified eight built-ins plus custom category, removed IDs gone, removed
  category screenshots in Others with manual source, retained/custom
  classifications and metadata preserved, v8 setting default, v9/v10 features
  working, persistence after reopen and clean `PRAGMA foreign_key_check`.
- Real SQLite fresh v10: category seeds and order, five-level folder depth
  limit, sixth-level refusal, duplicate sibling rejection, cycle and move
  conflict rejection without change, import into folder and Unfiled, OCR and
  metadata actions, direct vs recursive counts, combined folder scope with
  query/category/favorite/tag/date filters, 30-record folder-scoped pagination,
  folder deletion preserving metadata and tag links, and direct SQLite
  foreign-key and unique-sibling enforcement on a raw connection.
- Widget workflow: nested folder navigation, deleting a nested folder moves
  the screenshot to its parent while keeping favorite, note, category and OCR
  text, and folder-scoped search finds it with the updated path.
- Existing M21-B/C/D, import, OCR, search, batch, deletion and category tests
  continue to pass.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 228 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,346,868 bytes, exit 0) |

## Notes and limitations
- FFI SQLite runs the same SQLite SQL engine on the host but is not the
  Android sqflite plugin or device storage path. Native Android migration and
  all UI checks on the owner's phone remain PENDING DEVICE QA.
- The `test/m21b_test.dart` v9→v10 test and this v1→v10 test use synthetic data
  only; no personal archive is touched.

## Pending device checks
Use the updated `FINAL_DEVICE_QA_CHECKLIST.md`: install over existing data,
confirm the schema upgrade to v10 without data loss, run the folder, import,
batch move, folder-scoped search, category migration and accessibility items.
