# M21-C — Nested folder management interface — Test report

Date: 2026-12-25
Status: Host verified (widget and in-memory repository tests). Device checks
PENDING DEVICE QA. UI was not viewed on a physical device or emulator.

## Files changed or added
- `lib/app/folder_browser_view_model.dart`: Library Folders view state
  (root/nested/Unfiled navigation, breadcrumb path, folder list, direct
  screenshots with 30-item paging, counts map, refresh keeping loaded pages,
  back/goUp support).
- `lib/ui/core/widgets/folder_picker_sheet.dart`: reusable nested folder
  picker with visible destination path, root label (Unfiled / Top level),
  child navigation, excluded subtree IDs, create-folder-here action and
  explicit confirm button.
- `lib/ui/library/folders_view.dart`: Folder cards/list rows with direct and
  recursive counts, accessible overflow menus (New subfolder, Rename, Move,
  Delete), root/Unfiled/empty states, breadcrumbs, direct screenshots grid,
  load more, move conflict and delete conflict dialogs, delete confirmation
  that explains where direct screenshots and subfolders go.
- `lib/ui/library/library_screen.dart`: Library view toggle (“All screenshots”
  / “Folders”), folder view integration, header folder count, Android back
  handling for folder navigation while keeping selection back handling,
  sort/view-mode controls only in All view.
- `lib/ui/screenshot_details/details_screen.dart`: Folder section with current
  folder path (or Unfiled), Move to folder, Remove from folder.
- `lib/ui/settings/category_name_dialog.dart`: generic duplicate and save
  failure messages so folder dialogs reuse the same validation UI.
- `lib/core/constants/app_strings.dart`: folder UI strings and count and
  conflict messages.
- `test/m21c_test.dart`: 6 widget tests.
- Existing tests adjusted for the new Library view row and Details Folder
  section: `test/m15b_test.dart` (scroll to OCR text after note growth),
  `test/m17_test.dart` (wait for batch snackbar to clear before long-press).

## Behaviour verified on host
- Library All screenshots view remains the default; Folders toggle opens
  folder cards with folder name, direct count and recursive count; Unfiled
  entry shows unfiled count.
- Inside a folder shows immediate subfolders and only directly assigned
  screenshots; deeper screenshots are not shown as direct items.
- Breadcrumb navigation, root return, Android system back from nested folder
  and Unfiled views, and empty states for empty root, empty folder and empty
  Unfiled.
- Create root folder, create subfolder from header and folder overflow menu,
  rename via overflow menu, duplicate sibling name rejection
  (case-insensitive, trimmed), folder depth-limit disable state.
- Move folder picker shows the destination path, blocks excluded subtree,
  reports destination name conflicts without changing data, and moves when
  valid.
- Delete folder shows a confirmation with counts and destination; conflicting
  subfolder names block deletion before confirmation; direct screenshots and
  direct subfolders move to the parent/root while deeper descendants and
  screenshot files/rows are preserved.
- Folder picker supports nested navigation, creating a folder inside the
  picker, destination display, and explicit confirm/cancel.
- Details Folder section shows Unfiled or full path, moves a screenshot through
  the picker, and removes it from its folder.
- Folder view builds at 320 dp logical width with 2x text scaling in Light,
  Dark and System themes without exceptions; folder overflow menu is exposed
  with a tap semantics action and tooltip.
- Existing details Metadata, OCR, Personal note and Tags sections remain
  reachable; existing tests pass.

## Host checks (working dir `10_Application_Source/resibobai`)
| Check | Result |
|---|---|
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | All tests passed — 217 tests (exit 0) |
| `flutter build apk --debug` | Built `build/app/outputs/flutter-apk/app-debug.apk` (213,335,784 bytes, exit 0) |

## Notes and limitations
- These are widget tests against the in-memory `FakeScreenshotRepository` and
  widget pump tests; they are not native Android SQLite or device UI proof.
- Import into folders, multi-select move, and folder-scoped search are M21-D
  scope and are not included in this milestone.

## Pending device checks
Install the debug APK over existing v9/v10 data and confirm on the physical
phone: native SQLite upgrade to v10, folder create/rename/move/delete,
breadcrumb and Android back, Unfiled, conflict dialogs, folder picker and
Details Folder actions, TalkBack labels, 2x font, and Light/Dark/System
rendering. Add these to the final device QA checklist in M22.
