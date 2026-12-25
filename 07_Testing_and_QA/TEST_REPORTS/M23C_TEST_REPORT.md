# M23-C — Retire custom tags — Test report

Date: 2026-12-25
Status: Host verified (real SQLite FFI, in-memory repository and full widget
regression suite). Device checks PENDING DEVICE QA. UI was not viewed on a
physical device or emulator.

## Behaviour changes
- Removed active custom tag features:
  - deleted `ManageTagsScreen`, `TagSelectorSheet`/`TagChip`,
    `TagFilterChip`, the tag model and tag-name validation rules;
  - removed the Settings "Manage tags" entry and the empty Categories section;
  - removed the Details Tags section and tag attach/detach actions;
  - removed tag filter chips from Library and Search and the
    `selectTag`/`selectedTagId`/`tags` state from both view models;
  - removed `tags`, `tagsForScreenshot`, `createTag`, `renameTag`,
    `deleteTag`, `attachTag`, `detachTag`, `tagCounts` and the `tagId` query
    filter from the repository, SQLite database, in-memory fake and test
    wrappers.
- Preserved: personal notes, folders, categories, favorites, OCR text,
  original filenames, image paths, duplicate detection and existing tag rows
  plus `tags`/`screenshot_tags` tables (not deleted or rewritten).
- Search matches former tag names through legacy metadata and shows the
  "Previous tag" label in result snippets.

## Schema v12 migration (`_migrateRetireCustomTags`)
- Adds `screenshots.legacy_tags TEXT NOT NULL DEFAULT ''` and
  `search_legacy_tags TEXT NOT NULL DEFAULT ''` (fresh `onCreate` has the same
  columns).
- Copies linked tag names per screenshot, ordered by tag id, into
  `legacy_tags` (`", "` separated) and their normalized form into
  `search_legacy_tags`.
- Does not modify `updated_at`, notes, OCR, folders, category values or the
  `tags`/`screenshot_tags` rows.
- Runs inside the `onUpgrade` transaction for every older version.

## Files changed or added
- `lib/data/models/screenshot.dart`: legacy tag fields.
- `lib/data/services/resibo_database.dart`: schema v12, migration, legacy tag
  search, matched legacy tag names, removed tag APIs and tag filters.
- `lib/data/repositories/screenshot_repository.dart`: removed tag APIs and
  `tagId` parameters.
- `lib/app/library_view_model.dart`, `lib/app/search_view_model.dart`: removed
  tag state/queries.
- `lib/ui/library/library_screen.dart`, `lib/ui/search/search_screen.dart`:
  removed tag chips, "Previous tag" snippet label.
- `lib/ui/screenshot_details/details_screen.dart`: removed Tags section.
- `lib/ui/settings/settings_screen.dart`: removed Manage tags entry.
- `lib/core/constants/app_strings.dart`: added `legacyTagMatch`.
- Deleted `lib/ui/settings/manage_tags_screen.dart`,
  `lib/ui/screenshot_details/tag_selector_sheet.dart`,
  `lib/ui/core/widgets/tag_filter_chip.dart`, `lib/data/models/tag.dart`,
  `lib/core/utils/category_rules.dart`, `test/m16b_test.dart`.
- `test/m23c_test.dart`: 3 tests (fresh v12, v11→v12 migration with tag/link
  preservation and legacy search, view-model legacy tag search with filters).
- Updated tests for the retired tag APIs/schema v12: `test/m19b_test.dart`,
  `test/m20_host_qa_test.dart`, `test/m21b_test.dart`, `test/m21d_test.dart`,
  `test/m22_test.dart`, `test/m23b_test.dart`, `test/search_test.dart`,
  `test/support/fake_repository.dart`.

## Verified on host
- Fresh v12: legacy tag columns default empty; foreign-key check clean.
- Real SQLite v11→v12 with two tags on one screenshot and one on another:
  `legacy_tags` = `Receipt, Tax 2026`, `search_legacy_tags` =
  `receipt tax 2026`; `urgent` preserved; notes/OCR/folder/favorite/updated_at
  unchanged; `tags` (3 rows) and `screenshot_tags` (3 rows) remain.
- Legacy tag search works for `tax 2026` and `urgent`, combines with category,
  favorites and folder filters, and returns the matching former tag name.
- In-memory search and `SearchViewModel` match legacy tags, keep filters and
  query state after reset, and return the matching legacy tag name.
- Full suite passes with tag UI and tag APIs removed.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 219 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,314,184 bytes, exit 0) |

## Notes and limitations
- Native Android SQLite upgrade v11→v12 is PENDING DEVICE QA.
- Former tag values are searchable metadata only; there is no UI to view or
  edit them, by design.
- Legacy `tags`/`screenshot_tags` tables stay in the schema so no historical
  associations are discarded.

## Pending device checks
Install over existing data, confirm schema upgrades to v12, search by a former
tag name shows "Previous tag", notes and categories are unchanged, and
Settings/Details no longer show tag controls.
