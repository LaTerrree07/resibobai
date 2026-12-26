# Local search

Normalize query and fields in Dart consistently: lowercase, collapse
whitespace, trim. Match literal substring on normalized OCR text, filename,
custom display name, personal note, legacy category metadata and legacy tag
metadata separately; SQL uses bound `instr(field, ?) > 0` (no wildcard
interpretation of `%` or `_`). An empty
query shows guidance, not all results or false no-results. Preserve original
text and filename. Case-insensitive within Dart normalization limits; no typo
correction or semantic search. Pending/no-text/failed records still match by
filename; retained previous OCR text remains searchable.

Show actual counts, newest first by `imported_at` then `id`; support the
approved sort orders. 300 ms debounce; 30-record pages; discard stale
asynchronous results with a generation token. Keep filter, query and scroll on
return. Snippet text comes from actual original OCR text, note, tag, custom
name or filename; highlight only true matches using a reliable
normalized-to-original mapping; if mapping is unreliable show unhighlighted
relevant context. Use cyan container and deep-space text. No invented
summaries. Benchmark 1,000 and 5,000 records; FTS is deferred unless a measured
need is approved. https://sqlite.org/lang_corefunc.html

## Filters and folder scope (M21-D, consolidated in M23-F)

- Search and Library use one shared filter sheet
  (`lib/ui/core/widgets/filter_sheet.dart`) with exactly: Category, Folder
  (All folders, Unfiled, every folder path), Include subfolders, Imported date
  (All time, Today, Last 7 days, This month, Custom range) and Favorites only.
- Apply commits the draft filters in one refresh and closes the sheet. Reset
  resets only the draft; Apply is still required. Cancel discards changes.
- Include subfolders needs a specific folder and is disabled for All folders
  and Unfiled. It adds every descendant folder (`includeDescendantFolders`)
  and is off by default. A folder scope matches direct screenshots only unless
  Include subfolders is on.
- Filters combine with query text in the same SQL WHERE clause; counts use the
  same predicate so pagination stays accurate. Search results are de-duplicated
  by screenshot id on load and pagination.
- When a selected folder no longer exists, the folder filter resets to All
  folders. Invalid custom date ranges leave filters unchanged.
- Result cards show the folder path (for example `Work > Receipts`) or Unfiled.
- Library and Search each show one filter button. Inline category, tag, date,
  favorites, clear-filters, folder-scope and include-subfolders chips are
  removed. Search history UI is unchanged.
- Legacy custom category and tag names are matched through
  `search_legacy_category` and `search_legacy_tags`; matching result cards
  label them "Previous category" or "Previous tag". Active tag filters and
  tag APIs are removed; original `tags`/`screenshot_tags` rows stay stored.
- Global search spans all folders and Unfiled by default and still matches OCR
  text, OCR of pending/failed rows when present, personal notes, custom names
  and original filenames.
