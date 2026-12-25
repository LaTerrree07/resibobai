# M23-D — Simplify Library — Test report

Date: 2026-12-25
Status: Host verified (widget tests, in-memory repository, full regression
suite). Device checks PENDING DEVICE QA. UI was not viewed on a physical
device or emulator.

## Behaviour changes
- Library has exactly two primary views: **Screenshots** and **Folders**.
  Removed the old ChoiceChip view switch, inline Favorites chip, date chip,
  clear-filters chip, "All categories" chip and per-category browsing chips.
  No separate By Category or Favorites browsing tabs exist.
- New tonal segmented control (`TonalSegmentedControl`) with soft selected
  background, rounded container, emphasized typography, subtle 180 ms
  transition, semantics (button + selected, no checkmark) and 48 dp minimum
  targets. It scrolls horizontally at large text sizes to avoid overflow.
- One compact toolbar below the title: result count (`N screenshots` /
  `N folders`) plus, in Screenshots view, sorting menu, grid/list toggle and
  filter button with a small active-filter dot. The context-aware import icon
  stays in the Library header (Unfiled in Screenshots; open folder in Folders).
- Filter button opens a filter sheet with Category, Imported date presets
  (plus custom range) and Favorites only. Apply commits all filters in one
  refresh, Cancel discards changes, Reset returns the draft to defaults and
  requires Apply.
- View selection moved into `LibraryViewModel` (`LibrarySection`) so
  navigation is consistent:
  - Home category shortcut switches to Library → Screenshots, clears prior
    filters and applies that category.
  - Home Favorites shortcut switches to Library → Screenshots, clears prior
    filters and applies Favorites only.
  - Home "View all" switches to Library → Screenshots and clears filters.
  - Switching to Folders exits active selection mode; back navigation still
    exits selection first, then moves up one folder.
- Preserved nested folder navigation, breadcrumbs, Unfiled, batch actions
  (category, move to folder, favorite, share, delete), paging, sorting,
  grid/list mode, and context-aware import.

## Files changed or added
- `lib/ui/core/widgets/tonal_controls.dart`: tonal segmented control.
- `lib/ui/library/library_filter_sheet.dart`: Library filter sheet.
- `lib/app/library_view_model.dart`: `LibrarySection`, `selectSection`,
  `showScreenshots`, `applyFilters`.
- `lib/ui/library/library_screen.dart`: two-view header/toolbar, filter
  button, removed chip rows.
- `lib/app/app_shell.dart`: Home shortcuts force Screenshots and reset stale
  filters.
- `lib/core/constants/app_strings.dart`: `libraryViewScreenshots`, filter/
  apply/reset/category/importedDate/favoritesOnly strings.
- `test/m23d_test.dart`: 2 tests (view-model section/atomic filter/selection
  reset; widget flow for toolbar, filter sheet Apply/Reset/Cancel, date and
  favorites filters, Home shortcut navigation from Folders view).
- Updated UI tests for the new switch/filter flow: `test/m21c_test.dart`,
  `test/m21d_test.dart`, `test/m22_test.dart`, `test/library_test.dart`,
  `test/m15a_test.dart`.

## Verified on host
- Library shows two primary views, no `ChoiceChip`/`FilterChip` browsing rows,
  result count, sort menu, grid/list toggle and filter button.
- Filtering by Others, Gaming (empty state), Today and Favorites only works
  through the filter sheet; Cancel leaves filters unchanged; Reset needs Apply.
- From Folders view, Home category shortcut returns to Screenshots with only
  that category visible; Home Favorites returns to Screenshots with Favorites
  only and the sheet switch on; View all clears filters.
- Folders view remains usable at 2x text in Light, Dark and System themes
  without overflow.
- Context-aware import and batch move tests still pass.
- Full test suite passes.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 221 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,325,132 bytes, exit 0) |

## Notes and limitations
- Shared Library/Search filter sheet and folder scope inside the Library
  filter sheet arrive in M23-F; Search still uses its inline chips until then.
- Details category selection, Settings appearance options and date/folder
  sheets are modernized in M23-E.
- Native Android UI and gestures are PENDING DEVICE QA.

## Pending device checks
Install the debug APK, open Library, confirm the two-view segmented control
and toolbar fit in portrait and landscape, test the filter sheet Apply, Reset
and Cancel, verify Home category/favorites shortcuts always show Screenshots,
and confirm batch actions and folder back navigation behave as before.
