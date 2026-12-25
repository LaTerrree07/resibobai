# M23-G — Simplify remaining screens — Test report

Date: 2026-12-25
Status: Host verified (widget tests, full regression suite, debug APK build).
Device and visual checks PENDING DEVICE QA. The UI was not viewed on a physical
device or emulator.

## Behaviour changes
- **Home** order is now: brand header and headline, search entry, Import
  Screenshots, Favorites shortcut (full-width tonal button with real count),
  category shortcut chips with real counts and View all categories, then
  Recent screenshots with View all, then the compact archive summary strip.
  The empty and loading states stay below the shortcuts.
- **Details** order is now: image and View full image, name with Favorite and
  Rename actions, one compact card that groups Category (with Change category),
  Folder (with Move to folder, Remove from folder when filed) and Imported date,
  OCR status, Personal note, Recognized text, then Copy text and Share.
  The old separate Folder card at the bottom is removed.
  Category and Folder rows use a Wrap so the action moves under the text at
  320 dp width and 2x text, instead of overflowing.
- **Settings** keeps Light, Dark and System themes, archive actions, search
  history, privacy and intelligence, OCR information, licenses, About and
  brand wordmark. No custom category or tag management entries are shown.
  Signature UI v2, Manrope, branding and all three themes are unchanged.
- Existing actions, keys, semantics, 48 dp touch targets and share/delete app
  bar actions are preserved.

## Files changed
- `lib/ui/home/home_screen.dart`: reordered sections, Favorites as a
  full-width shortcut, summary strip moved after Recent.
- `lib/ui/screenshot_details/details_screen.dart`: reordered sections and one
  compact Category/Folder/Imported card using Wrap.
- `test/m23g_test.dart`: 3 new tests (Home priority order, Details priority
  and compact card order, Settings has no custom category/tag entries).
- Updated layout-order scroll steps in `test/library_test.dart`,
  `test/m13_ui_test.dart`, `test/m15b_test.dart`, `test/ocr_test.dart`.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 230 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,326,167 bytes, exit 0) |

## Notes and limitations
- Home archive summary strip is now below Recent screenshots.
- Details long content needs scrolling as before; tests that check lower
  sections scroll first.
- Native Android UI, scrolling and gestures are PENDING DEVICE QA.

## Pending device checks
Install the debug APK and check Home order, Details order and compact
category/folder card at normal and large text, and Settings in Light, Dark and
System themes.
