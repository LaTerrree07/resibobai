# Local search

Normalize query and fields in Dart consistently: lowercase, collapse
whitespace, trim. Match literal substring on normalized OCR text, filename,
custom display name, personal note and tag names separately; SQL uses bound
`instr(field, ?) > 0` (no wildcard interpretation of `%` or `_`). An empty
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

## Filters and folder scope (M21-D)

- Search spans all folders by default.
- Folder scope selects one folder (`folderId`) and by default matches direct
  screenshots only. "Include subfolders" adds every descendant folder
  (`includeDescendantFolders`); it is off by default and turns off when All
  folders is chosen.
- Folder scope combines with query text, category, tag, favorites-only and
  imported-date range filters in the same SQL WHERE clause; counts use the same
  predicate so pagination stays accurate.
- When a selected folder no longer exists, the scope resets to all folders.
- Clear filters resets category, tag, folder scope, include-subfolders,
  favorites and date filters; the query text stays.
- Result cards show the folder path (for example `Work > Receipts`) or Unfiled.
- The Search screen shows an "All folders" chip that opens a folder scope sheet
  listing every folder path, and an "Include subfolders" chip when a folder is
  selected.
