# SQLite schema v12 — resibobai.db

Use sqflite; enable foreign keys in `onConfigure` on every connection; use
transactions for DB-only operations; migrations are versioned and
non-destructive. Store UTC Unix milliseconds and relative archive paths; use
parameter binding. Never store image bytes in the DB. Never reset or delete the
user database on a migration error. Current `schemaVersion` is 12 (v1.2 Smart
Organization Update).

## screenshots

| column | type / constraint |
|---|---|
| id | INTEGER PRIMARY KEY (monotonic ID allocation; never reuse a filename while the file exists) |
| image_path | TEXT NOT NULL UNIQUE, app-generated relative `images/` path |
| original_filename | TEXT NOT NULL |
| category_id | INTEGER NOT NULL DEFAULT 6 REFERENCES categories(id) |
| category_source | TEXT NOT NULL DEFAULT 'automatic' CHECK automatic/manual |
| folder_id | INTEGER REFERENCES folders(id) ON DELETE SET NULL (nullable; null = Unfiled) |
| ocr_text | TEXT NOT NULL DEFAULT '' |
| search_text | TEXT NOT NULL DEFAULT '' — normalized OCR text only |
| search_filename | TEXT NOT NULL DEFAULT '' — normalized filename |
| display_name | TEXT nullable — custom display name |
| search_display_name | TEXT NOT NULL DEFAULT '' |
| is_favorite | INTEGER NOT NULL DEFAULT 0 CHECK 0/1 |
| personal_note | TEXT NOT NULL DEFAULT '' |
| search_note | TEXT NOT NULL DEFAULT '' |
| content_sha256 | TEXT nullable — SHA-256 of archived bytes |
| ocr_status | TEXT NOT NULL CHECK pending/processing/recognized/no_text/failed |
| ocr_error_code | TEXT nullable, sanitized code only |
| ocr_attempts | INTEGER NOT NULL DEFAULT 0 CHECK >= 0 |
| imported_at | INTEGER NOT NULL |
| updated_at | INTEGER NOT NULL |
| file_size_bytes | INTEGER NOT NULL DEFAULT 0 CHECK >= 0 |
| lifecycle_status | TEXT NOT NULL CHECK importing/ready/deleting |
| legacy_category | TEXT NOT NULL DEFAULT '' — former custom category name |
| search_legacy_category | TEXT NOT NULL DEFAULT '' — normalized former category |
| legacy_tags | TEXT NOT NULL DEFAULT '' — former tag names, `, ` separated |
| search_legacy_tags | TEXT NOT NULL DEFAULT '' — normalized former tag names |

Indexes: `idx_screenshots_category_id`, `idx_screenshots_folder_id`,
`idx_screenshots_imported_at`, `idx_screenshots_ocr_status`,
`idx_screenshots_content_sha256`.

Legacy category and tag columns are searchable metadata only. There is no UI
to view or edit them. Search result cards label matches as "Previous category"
or "Previous tag".

## folders

| column | type / constraint |
|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT |
| parent_id | INTEGER REFERENCES folders(id) ON DELETE SET NULL (null = root) |
| name | TEXT NOT NULL (trimmed, 1–50 chars, no control characters) |
| name_key | TEXT NOT NULL (normalized name) |
| created_at | INTEGER NOT NULL |
| updated_at | INTEGER NOT NULL |

Indexes: unique `idx_folders_sibling_name_key` on
`(COALESCE(parent_id, 0), name_key)`, and `idx_folders_parent_id`.
Folders are virtual: folder changes only update SQLite metadata. Image files
never move. Maximum depth is five levels. Folder deletion moves direct
screenshots and direct subfolders to the parent (or Unfiled / top level for a
root folder), keeps deeper descendants, and is blocked before any change when
sibling names would conflict.

## categories

`id INTEGER PRIMARY KEY`, `name TEXT NOT NULL UNIQUE`,
`name_key TEXT NOT NULL` (unique index `idx_categories_name_key`),
`is_builtin INTEGER NOT NULL DEFAULT 1 CHECK 0/1`, `sort_order INTEGER NOT
NULL`.

Only the eight built-in categories exist (stable IDs, sort order in
parentheses): Chats (1), Receipts (2), Work & Study (3), Notes (4), Gaming (8),
Shopping (9), Social Media (11), Others (6, always last). Custom categories
were retired in schema v11. Former custom category names live in
`screenshots.legacy_category` / `search_legacy_category`. Screenshots in a
retired custom category move to Others with `category_source = manual`.
Former custom categories with screenshots get a folder under the root
**Migrated categories** for screenshots that were Unfiled; existing folder
assignments, names and files are preserved.

## tags and screenshot_tags (legacy, retained)

- `tags(id INTEGER PRIMARY KEY, name TEXT NOT NULL, name_key TEXT NOT NULL)` with
  unique index `idx_tags_name_key`.
- `screenshot_tags(screenshot_id, tag_id, PRIMARY KEY(screenshot_id, tag_id))`
  with foreign keys `ON DELETE CASCADE` on link rows only, plus index
  `idx_screenshot_tags_tag`.

Active tag UI and tag APIs were retired in schema v12. The tables stay
untouched so historical associations are not discarded. The v12 migration
copies linked tag names per screenshot into `legacy_tags` and
`search_legacy_tags`; search matches them and shows "Previous tag".

## app_settings

`key TEXT PRIMARY KEY, value TEXT NOT NULL`. Defaults: `theme_mode=system`,
`onboarding_completed=false`, `library_view_mode=grid`,
`library_sort_order=newest_first`, `search_history_enabled=false`.

## recent_searches

`id INTEGER PRIMARY KEY, query_key TEXT NOT NULL UNIQUE, display_query TEXT NOT
NULL, last_used_at INTEGER NOT NULL`, with index
`idx_recent_searches_last_used`. Search history is local-only, off by default,
and keeps at most 20 unique entries.

## Migration history (sequential, transactional `onUpgrade`)

| version | change |
|---|---|
| 1 | base screenshots/categories/settings schema with `search_filename` |
| 2 | additive `display_name`, `search_display_name` |
| 3 | category `name_key`/`is_builtin`, normalized keys, seed missing built-ins |
| 4 | additive `screenshots.is_favorite` |
| 5 | additive `personal_note`, `search_note` |
| 6 | `tags`, `screenshot_tags`, indexes |
| 7 | additive `content_sha256`, index |
| 8 | `recent_searches`, index, `search_history_enabled=false` setting |
| 9 | simplify categories: retire built-in IDs 5, 7, 10, 12; their screenshots move to Others with `category_source=manual`; retained IDs, custom categories and all metadata are preserved |
| 10 | add `folders` table, indexes, nullable `screenshots.folder_id` with FK; existing rows become Unfiled |
| 11 | retire custom categories: add `legacy_category`, `search_legacy_category`; move custom-category screenshots to Others with manual source; create/reuse **Migrated categories** folders for Unfiled screenshots of used custom categories; keep existing folder assignments and files; remove custom category rows and normalize built-in order |
| 12 | retire custom tags: add `legacy_tags`, `search_legacy_tags`; copy linked tag names and normalized values from `tags`/`screenshot_tags`; keep original tag rows, notes, OCR, folders, favorites and `updated_at` unchanged |

`onCreate` produces the same final v12 schema and seeds. `onUpgrade` runs every
intermediate step when a user skips versions. All steps are additive or
data-preserving.

## Verification status

- Host FFI SQLite tests (`test/m21b_test.dart`, `test/m22_test.dart`,
  `test/m23b_test.dart`, `test/m23c_test.dart`) verify fresh v12 creation,
  sequential v1→v12 upgrades with legacy categories, custom category and
  screenshot migration, v9→v10, v10→v11, v11→v12 tag/link preservation and
  legacy search, foreign-key checks, unique sibling names, folder
  deletion/move behavior, folder-scoped filters and pagination on the real
  SQLite engine.
- Native Android SQLite upgrade on the owner's phone is PENDING DEVICE QA.
