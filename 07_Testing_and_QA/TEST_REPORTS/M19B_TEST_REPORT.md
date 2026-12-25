# M19-B — Imported-date filters test report

Date: 2026-12-25
Previous verified checkpoint: M19-A `f1dafed` on `origin/develop`.

## Schema
- No schema change: schema stays at v8. Queries use the existing
  `idx_screenshots_imported_at` index on `imported_at`.

## Implementation
- `ImportDateFilter` model with presets All time, Today, Last 7 days,
  This month and Custom range. Bounds are resolved from local calendar days
  to UTC milliseconds: inclusive `importedFromMs` and exclusive
  `importedToMs`. The exclusive upper bound is local midnight of the day
  after the ending day, so the whole ending local day is included. DateTime
  local construction handles month, year and daylight-saving boundaries.
- Last 7 days means today plus the previous six local calendar days.
- Custom range validation: missing dates or start after end returns a
  message; `resolveBounds` then returns no bounds and view models ignore the
  invalid filter, keeping the previous filter active.
- Repository: `importedFromMs`/`importedToMs` added to `readyScreenshots`,
  `countReady`, `searchReady` and `countSearchReady`. SQL uses bound
  parameters (`imported_at >= ?` and `imported_at < ?`) combined with
  category, favorite, tag and keyword clauses. Existing ordering and
  30-record paging are unchanged.
- LibraryViewModel and SearchViewModel: `dateFilter`, `hasActiveFilters`
  includes dates, filters passed to first page, count and load-more calls,
  `selectDateFilter`, `clearDateFilter`, and `clearAllFilters` (resets
  category, favorites, tag and date; Search keeps the query text). A filter
  change clears Library selection as before.
- UI: shared `DateFilterChip` in Library and Search chip rows. The chip
  label shows the active filter (for example "Today" or the custom dates) so
  active filters stay visible. Tapping opens a bottom sheet with All time,
  Today, Last 7 days, This month and Custom range (system date range picker).
  An ActionChip "Clear filters" appears when any filter is active; tapping a
  selected chip resets that individual filter. Library header count reflects
  the filtered total when any filter is active.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" — 193 tests (12 new in `test/m19b_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA |

### Coverage added (`test/m19b_test.dart`)
- Boundary unit tests for All time, Today (first and last millisecond of the
  local day), Last 7 days, This month (including December to January),
  Custom range ending-day inclusion and next-day exclusion.
- Custom validation: reversed range invalid and ignored; same-day range
  valid; equality compares calendar days.
- Library: Today, Last 7 days, Custom; invalid custom ignored; combined
  date + category + favorite + tag; clear all filters; header/filters state.
- Search: date + query; date alone browses without a query; invalid ignored;
  clear date; clear all filters returns to idle; counts correct.
- UI: Search Date chip opens the sheet, selecting Today filters to 1 result,
  Clear filters restores both results.

## PENDING DEVICE QA
- Real SQLite date filtering and the system date range picker on the phone;
  timezone change and midnight boundary behavior on the device; TalkBack
  labels and 2x text layout of the date sheet.

## Limitations
- Host tests use the in-memory repository fake. SQL date clauses use bound
  parameters and are covered by review; real SQLite execution is checked in
  final device QA. Host tests run in the machine's local timezone; DST
  behavior relies on Dart local DateTime arithmetic.
