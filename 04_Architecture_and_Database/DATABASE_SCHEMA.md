# SQLite schema v10 — resibobai.db

Use sqflite; enable foreign keys in `onConfigure` on every connection; use
transactions for DB-only operations; migrations are versioned and
non-destructive. Store UTC Unix milliseconds and relative archive paths; use
parameter binding. Never store image bytes in the DB. Never reset or delete the
user database on a migration error.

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

Indexes: `idx_screenshots_category_id`, `idx_screenshots_folder_id`,
`idx_screenshots_imported_at`, `idx_screenshots_ocr_status`,
`idx_screenshots_content_sha256`.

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

Built-in seed categories (stable IDs, sort order in parentheses): Chats (1),
Receipts (2), Work & Study (3), Notes (4), Gaming (8), Shopping (9), Social
Media (11), Others (6, always last). Custom categories start at ID 100.

## tags and screenshot_tags

- `tags(id INTEGER PRIMARY KEY, name TEXT NOT NULL, name_key TEXT NOT NULL)` with
  unique index `idx_tags_name_key`.
- `screenshot_tags(screenshot_id, tag_id, PRIMARY KEY(screenshot_id, tag_id))`
  with foreign keys `ON DELETE CASCADE` on link rows only, plus index
  `idx_screenshot_tags_tag`. Maximum 20 tags per screenshot.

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

`onCreate` produces the same final v10 schema and seeds. `onUpgrade` runs every
intermediate step when a user skips versions. All steps are additive or
data-preserving.

## Verification status

- Host FFI SQLite tests (`test/m21b_test.dart`, `test/m22_test.dart`) verify
  fresh v10 creation, sequential v1→v10 upgrade with legacy categories, custom
  category and screenshot migration, v9→v10 upgrade, foreign-key checks,
  unique sibling names, folder deletion/move behavior, combined folder-scoped
  search and pagination on the real SQLite engine.
- Native Android SQLite upgrade on the owner's phone is PENDING DEVICE QA.
