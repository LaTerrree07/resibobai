# SQLite schema v1 — resibobai.db
Use sqflite; enable foreign keys in onConfigure; transactions for DB-only operations; migrations versioned/non-destructive. Store UTC Unix milliseconds, relative archive paths; parameter binding. Do not store image bytes in DB. Exact field contract:

| screenshots column | type/constraint |
|---|---|
| id | INTEGER PRIMARY KEY (monotonic ID allocation, never reuse a filename while file exists) |
| image_path | TEXT NOT NULL UNIQUE, app-generated relative images/ path |
| original_filename | TEXT NOT NULL |
| category_id | INTEGER NOT NULL REFERENCES categories(id), default 6 |
| category_source | TEXT NOT NULL CHECK automatic/manual, default automatic |
| ocr_text | TEXT NOT NULL DEFAULT empty |
| search_text | TEXT NOT NULL DEFAULT empty; normalized OCR text only, filename normalized separately for matching as described in SEARCH_ENGINE.md |
| ocr_status | TEXT NOT NULL CHECK pending/processing/recognized/no_text/failed |
| ocr_error_code | TEXT nullable, sanitized code only |
| ocr_attempts | INTEGER NOT NULL DEFAULT 0 CHECK >=0 |
| imported_at | INTEGER NOT NULL |
| updated_at | INTEGER NOT NULL |
| file_size_bytes | INTEGER NOT NULL CHECK >=0 |
| lifecycle_status | TEXT NOT NULL CHECK importing/ready/deleting |

categories: id INTEGER PRIMARY KEY; name TEXT NOT NULL UNIQUE; sort_order INTEGER NOT NULL. Seed stable IDs 1 Chats, 2 Receipts, 3 Work & Study, 4 Notes, 5 Memes, 6 Others. app_settings: key TEXT PRIMARY KEY, value TEXT NOT NULL. Seed theme_mode=system, onboarding_completed=false, library_view_mode=grid, library_sort_order=newest_first. Index category_id, imported_at, ocr_status; consider combined category/date after measurement. Sort date then id deterministically. Query only ready rows for normal lists/counts/search; lightweight projections exclude full text for grid. Preserve manual category with conditional update inside transaction. Never reset user DB on migration error.

Implementation refinement for filename search: store normalized OCR and normalized filename as separate searchable fields by either adding `search_filename TEXT NOT NULL DEFAULT ''` in fresh v1 before first migration, or consistently matching a Dart-normalized filename with paginated correct results. Prefer the additional derived column (proposed nonbreaking v1 detail; no extra table); avoid ASCII-only SQLite lower for filename normalization. Record choice. Keep original filename intact. Do not match a phrase across artificial field boundaries.
