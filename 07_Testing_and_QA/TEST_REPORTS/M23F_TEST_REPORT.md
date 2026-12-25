# M23-F — Consolidate filters and By Category — Test report

Date: 2026-12-25
Status: Host verified (widget tests, view-model tests, in-memory repository,
full regression suite). Device checks PENDING DEVICE QA. UI was not viewed on a
physical device or emulator.

## Behaviour changes
- One shared filter sheet (`lib/ui/core/widgets/filter_sheet.dart`) is used
  by **both** Library and Search. It contains exactly:
  - Category (All + eight built-ins),
  - Folder (All folders, Unfiled, and every folder path),
  - Include subfolders (needs a specific folder; disabled for All/Unfiled),
  - Imported date (All time, Today, Last 7 days, This month, Custom range),
  - Favorites only.
  It uses compact tonal single-choice pills (no checkmarks) and switches,
  with Apply, Reset and Cancel:
  - Apply commits every filter in one refresh and closes the sheet.
  - Cancel discards draft changes.
  - Reset returns the draft to defaults; Apply is required to commit.
- Removed all inline filter controls:
  - Library has only the compact toolbar filter button (`library-filter-button`).
  - Search has one filter button (`search-filter-button`) next to the search
    field; removed All folders, folder chip, Include subfolders chip, date
    chip, Clear filters chip, Favorites chip and category chips.
  - Deleted `library_filter_sheet.dart` and `date_filter_chip.dart`.
- `LibraryViewModel` now supports folder scope, Unfiled-only and Include
  subfolders alongside category, favorites and date; `SearchViewModel` adds
  Unfiled-only and a combined `applyFilters`. Both reset stale folder filters
  when the folder no longer exists. Invalid custom date ranges leave filters
  unchanged.
- Search results are de-duplicated by screenshot id on load and pagination.
- Preserved: global Search, OCR text, custom names, original filenames,
  personal notes, former category and former tag metadata search with
  "Previous tag" label, Home category shortcuts opening Library → Screenshots
  with the category filter applied (now reflected in the sheet), nested folder
  navigation, breadcrumbs, Unfiled, batch actions and context-aware import.
- No separate By Category view exists; Home shortcuts are the category entry
  points.

## Files changed or added
- `lib/ui/core/widgets/filter_sheet.dart`: shared `FilterValues` and
  `showFilterSheet`.
- Deleted `lib/ui/library/library_filter_sheet.dart` and
  `lib/ui/core/widgets/date_filter_chip.dart`.
- `lib/app/library_view_model.dart`, `lib/app/search_view_model.dart`:
  folder/Unfiled scope, `applyFilters`, stale folder reset, result de-dupe.
- `lib/ui/library/library_screen.dart`, `lib/ui/search/search_screen.dart`:
  shared sheet and single filter buttons; removed inline chips and folder
  scope sheet.
- `lib/core/constants/app_strings.dart`: filter scope hint.
- `test/m23f_test.dart`: 3 tests (Library view-model folder/Unfiled/combined
  filters; Search view-model all search fields and uniqueness; widget flow for
  both screens using the shared sheet with all five filters, Cancel/Reset/
  Apply, legacy tag search and Home category shortcut reflected in the sheet).
- Updated UI tests for the shared sheet: `test/m19b_test.dart`,
  `test/search_test.dart`, `test/m21d_test.dart`, `test/m22_test.dart`,
  `test/m23d_test.dart`.

## Verified on host
- Library and Search show no FilterChip/ChoiceChip/ActionChip controls.
- Shared sheet has Category, Folder, Include subfolders, Imported date and
  Favorites only in both screens and lists folder paths.
- Folder scope direct vs include subfolders, Unfiled, category, favorites,
  date and combined filters return the expected screenshots in Library and
  Search.
- Cancel preserves current filters; Reset needs Apply.
- Search still matches OCR text, personal note, custom name, original
  filename, legacy category and legacy tag metadata; results contain no
  duplicate ids.
- Home category shortcut opens Library Screenshots and the sheet shows that
  category selected.
- Full test suite passes.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 227 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,326,713 bytes, exit 0) |

## Notes and limitations
- Shared filter sheet is intentionally identical for Library and Search; each
  screen keeps its own independent filter state.
- Unused filter-related strings/widgets will be cleaned in M23-H.
- Native Android UI and gestures are PENDING DEVICE QA.

## Pending device checks
Install the debug APK, open Library and Search, confirm one filter button on
each screen, exercise every sheet filter with Apply, Reset and Cancel in Light,
Dark and System themes, verify folder/Unfiled results, legacy metadata search
and Home category shortcuts.
