# M16-B — Custom tags and tag search test report

Date: 2026-12-25
Previous verified checkpoint: M16-A `9975685` on `origin/develop`.

## Changes
- Schema version 6 (additive): `tags(id, name, name_key)` with unique index
  `idx_tags_name_key`, and `screenshot_tags(screenshot_id, tag_id, PRIMARY KEY
  (screenshot_id, tag_id))` with `ON DELETE CASCADE` on both foreign keys and
  index `idx_screenshot_tags_tag(tag_id)`. v5→v6 creates both tables and
  indexes; `onCreate` produces the same schema. Existing screenshots and data
  are untouched. Deletion cascades affect tag links only, never screenshots.
- `Tag` and `TagCount` models. Repository: `tags`, `tagsForScreenshot`,
  `createTag`, `renameTag`, `deleteTag` (returns linked screenshot count; removes
  links only), `attachTag` (idempotent; throws at 20 tags per screenshot),
  `detachTag`, `tagCounts`. Tag names trimmed, 1–30 Unicode characters,
  controls rejected, case/whitespace-normalized uniqueness.
- Search: tag names are matched through `EXISTS` on normalized tag names so
  multiple matching tags never duplicate result rows; a correlated subquery
  returns `matchedTagName` for the snippet label "Tag". Priority of snippet
  source labels: recognized text, Personal note, Tag, display name, file name.
  `tagId` filter combines (AND) with query, category and favorites in Library
  and Search; filter-only browsing works in Search.
- Details: wrapping tag chips with per-chip remove, and an Add tags sheet with
  search, checkboxes to attach/detach, New tag dialog, 20-tag counter and
  limit message. Changes apply immediately.
- Library and Search: compact Tag filter chip opening a single-tag sheet.
- Settings > Manage tags: list with linked counts, add, rename and delete with
  confirmation showing the affected count; delete keeps screenshots and data.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" 157 tests (7 new in `test/m16b_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA (host-first authorization) |

New tests cover: tag name rules, duplicate rejection, attach idempotence,
20-tag limit, detach for one screenshot, global rename, global delete keeping
screenshots with accurate count, link cleanup on screenshot deletion, tag
search without duplicate rows, combined filters in repository/Search/Library,
Details add/create/detach flow, Manage tags add/rename/delete flow, and the
"Tag" snippet label on the Search screen.

## PENDING DEVICE QA
- Real v5→v6 SQLite migration with existing records, foreign-key cascade
  behavior and transaction rollback on the phone.
- Chips wrapping at 2x text, TalkBack labels for checkbox rows and sheet
  layout with keyboard open.

## Limitations
Host tests use the in-memory repository fake. SQL `EXISTS` and cascade
behavior are covered by host tests only until device QA runs.
