# M23-E — Modernize selected states — Test report

Date: 2026-12-25
Status: Host verified (widget tests and full regression suite). Device checks
PENDING DEVICE QA. UI was not viewed on a physical device or emulator.

## Behaviour changes
- Added `TonalChoiceTile` in `lib/ui/core/widgets/tonal_controls.dart`:
  single-choice row with soft tonal selected background
  (`secondaryContainer`), rounded corners, emphasized typography, 180 ms
  background and text-style transitions, no radio icon or checkmark,
  semantics button + selected state and a minimum 48 dp touch target.
- Applied tonal single-choice rows to:
  - Details category selector sheet (eight built-ins; no radio icons, no
    dividers inside the option list);
  - Settings appearance options (Light / Dark / System; no check/circle
    icons or dividers);
  - Library filter sheet imported-date presets and custom-range row;
  - Search folder scope sheet (All folders and each folder path) replaces the
    old checkmark ListTiles.
- Existing tonal segmented control stays for the Library Screenshots /
  Folders switch; all single-choice controls now use tonal states instead of
  checkmarks or radio icons.
- Meaningful checkmarks kept for multi-selection and status feedback
  (screenshot selection overlay, OCR status icons, batch selection, progress
  screens). Accessibility semantics, 48 dp targets, Signature UI v2, Manrope,
  branding and all themes are unchanged.

## Files changed or added
- `lib/ui/core/widgets/tonal_controls.dart`: added `TonalChoiceTile`.
- `lib/ui/screenshot_details/category_selector_sheet.dart`: tonal category
  options, keys `category-option-<id>`.
- `lib/ui/settings/settings_screen.dart`: tonal appearance options.
- `lib/ui/library/library_filter_sheet.dart`: tonal date presets and custom
  range row.
- `lib/ui/search/search_screen.dart`: tonal folder scope options.
- `test/m23e_test.dart`: 3 widget tests (tonal controls semantics, 48 dp
  targets and no check icons; category selector tonal rows and manual save;
  Settings appearance tonal rows and Dark selection).
- Updated `test/m21d_test.dart` and `test/m22_test.dart` to use the tonal
  folder scope rows.

## Verified on host
- Tonal segmented control and choice tile report button + selected semantics,
  have no check/radio icons, keep 48 dp minimum height, and change selection
  with animation.
- Category selector shows eight tonal rows, no `ListTile`, no radio or check
  icons, exposes selected semantics, and saving applies a manual category.
- Settings shows three tonal appearance rows, no check icons, exposes selected
  semantics, and tapping Dark persists `ThemeMode.dark`.
- Folder scope sheet selection works with tonal rows.
- Full test suite passes.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 224 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,325,258 bytes, exit 0) |

## Notes and limitations
- Shared Library/Search filter sheet and removal of Search inline chips are
  planned for M23-F; the folder scope sheet modernized here will be replaced
  by that shared sheet.
- Native Android UI, TalkBack and large-text appearance are PENDING DEVICE QA.

## Pending device checks
Install the debug APK, open Details → Change category, Settings → Theme and
Search → folder scope, confirm tonal selected states match in Light, Dark and
System themes, read correctly with TalkBack, and stay usable at 2x text.
