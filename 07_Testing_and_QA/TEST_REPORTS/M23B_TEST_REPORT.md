# M23-B — Retire custom categories — Test report

Date: 2026-12-25
Status: Host verified (real SQLite FFI, in-memory repository and widget
regressions). Device checks PENDING DEVICE QA. UI was not viewed on a physical
device or emulator.

## Behaviour changes
- Only the eight built-in categories remain: Chats, Receipts, Work & Study,
  Notes, Gaming, Shopping, Social Media, Others.
- Custom category creation and management removed:
  - deleted `ManageCategoriesScreen` and its Settings entry;
  - removed the "New category" action from the Details category selector;
  - removed `createCategory`, `renameCategory`, `deleteCategory`,
    `countForCategory` from the repository, SQLite database, in-memory fake
    and test wrappers;
  - Home/Library/Search use the fixed built-in category list instead of
    loading categories from the database on every refresh/search.
- Preserved: automatic categorization, manual category correction (saved with
  `category_source=manual` so OCR retries never overwrite it), favorites,
  notes, tags (until M23-C), folders, OCR text and image paths.
- Search: former custom category names are matched as searchable legacy
  metadata and shown with the "Previous category" label in result cards.

## Schema v11 migration (`_migrateRetireCustomCategories`)
- Adds `screenshots.legacy_category TEXT NOT NULL DEFAULT ''` and
  `search_legacy_category TEXT NOT NULL DEFAULT ''` (fresh `onCreate` has the
  same columns).
- Runs inside the `onUpgrade` transaction for every older version.
- Screenshots in custom categories move to Others with `category_source =
  manual`; their former category name is stored in `legacy_category` and its
  normalized form in `search_legacy_category`.
- For each custom category that has screenshots, a folder is created under a
  root folder named **Migrated categories** (existing root or child folders
  with the same normalized name are reused, never renamed or overwritten).
  Screenshots that are still Unfiled are assigned to that folder; existing
  folder assignments are preserved. Custom categories with no screenshots get
  no folder.
- Custom category rows are removed from `categories`; retained built-in sort
  order is normalized. No screenshots or files are deleted.
- Custom category names longer than 50 characters are trimmed for the folder
  name; invalid/empty names fall back to `Category <id>`.

## Files changed or added
- `lib/data/models/screenshot.dart`: legacy category fields.
- `lib/data/services/resibo_database.dart`: schema v11, migration, legacy
  search clauses, removed custom category methods.
- `lib/data/repositories/screenshot_repository.dart`: removed custom category
  APIs.
- `lib/app/library_view_model.dart`, `home_view_model.dart`,
  `search_view_model.dart`: built-in category list, fewer queries.
- `lib/ui/screenshot_details/category_selector_sheet.dart`: eight built-ins
  only, no create action.
- `lib/ui/search/search_screen.dart`: "Previous category" snippet label.
- `lib/ui/settings/settings_screen.dart`: Manage categories entry removed.
- `lib/ui/settings/category_name_dialog.dart`, `lib/core/utils/category_rules.dart`,
  `lib/core/constants/app_strings.dart`: removed category-name validation/
  defaults; added legacy category match label.
- Deleted `lib/ui/settings/manage_categories_screen.dart` and
  `test/m16a_test.dart` (obsolete custom category tests).
- `test/m23b_test.dart`: 3 real SQLite tests; `test/m21a_test.dart` rewritten
  for the retained contract; `test/m21b_test.dart`, `test/m22_test.dart`,
  `test/m20_host_qa_test.dart`, `test/search_test.dart` updated for schema v11
  and migration behaviour.

## Verified on host
- Fresh v11: eight built-ins only, legacy columns exist, manual category
  correction works, foreign-key check clean.
- Real SQLite v10→v11 with custom categories (School, unused Travel Plans,
  Invoices 2026): built-ins only afterwards; used categories become folders
  under Migrated categories; unused category gets no folder; Unfiled
  screenshots assigned to migrated folder; screenshot already in a folder kept
  its folder; metadata preserved; former category searchable and combinable
  with favorites/folder scope.
- Existing `Migrated categories` root and `School` child are reused without
  new/renamed folders or changed timestamps; existing folder assignment kept.
- Sequential v1→v11 migration covers v1→v11 in one open and stays clean.
- Full widget suite passes with the removed custom category UI.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 223 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,338,920 bytes, exit 0) |

## Notes and limitations
- Native Android SQLite upgrade v10→v11 is PENDING DEVICE QA; host FFI uses
  the same SQLite SQL engine with synthetic fixtures only.
- Tag tables and tag UI/APIs remain until M23-C.

## Pending device checks
Install over existing data, confirm schema upgrades to v11, custom categories
move to Others with searchable "Previous category" metadata, migrated folders
appear under Migrated categories, existing folders and screenshots are
unchanged.
