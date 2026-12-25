# M16-A — Custom categories test report

Date: 2026-12-25
Previous verified checkpoint: M15-B `f011a05` on `origin/develop`.

## Changes
- No schema change was needed: schema v5 already provides `categories.name_key`
  (unique index), `is_builtin`, `sort_order` and stable IDs from M14-B.
- Repository: `createCategory(name)` (custom IDs start at 100, sort order after
  built-ins, duplicate normalized name check across built-ins and customs),
  `renameCategory(id, name)` (custom only, uniqueness check), `deleteCategory(id)`
  (one transaction: all rows in the category, any lifecycle state, move to
  Others with `manual` source; category row deleted; screenshots and their
  files, OCR, notes, tags and favorite state are kept), `countForCategory(id)`
  across all lifecycle states.
- Rules in `core/utils/category_rules.dart`: trimmed 1–40 Unicode characters,
  blank and control characters rejected, case/whitespace-normalized uniqueness.
- Category ordering keeps Others last; custom categories appear after the
  built-ins and before Others in pickers, filters and Home's View all list.
- `Screenshot.categoryLabel` resolves the real category name from SQL
  (`category_name` subquery) in `getById`, library and search queries so custom
  names show on cards and Details. Home loads categories from the repository.
- Details category picker loads all categories and has a New category action
  that creates and selects a custom category.
- Settings > Manage categories: add, rename and delete custom categories;
  built-ins show a lock and have no edit/delete actions; delete confirmation
  shows the exact number of affected screenshots and explains that screenshots
  move to Others and are kept.
- Library and Search self-heal when the selected category is deleted (selection
  resets to All).

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" (8 new in `test/m16a_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA (host-first authorization) |

New tests cover: name rules, create/duplicate/built-in-name rejection, custom
ID allocation, built-in protection, rename and duplicate rename, delete moving
ready and importing rows to Others with data preserved, custom category label
in library/search and manual assignment surviving OCR completion, management
UI add/duplicate/rename/delete flows, picker custom category creation, Settings
entry, and deleted-filter reset in Library.

## PENDING DEVICE QA
- Real SQLite transaction behavior for create/rename/delete on the phone and
  foreign-key integrity after deleting a custom category.
- Layout at 2x text and TalkBack labels for management rows and dialogs.

## Limitations
Host tests use the in-memory repository fake. No schema migration was required
for this feature; the database schema stays at version 5.
