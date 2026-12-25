# M06 — Library and details test report

Date: 2026-12-25
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/app/home_view_model.dart`: real archive/OCR counts, recent ready
  records (limit 6) and per-category counts; refreshes when the repository
  reports committed changes.
- `lib/app/library_view_model.dart`: real ready records, category filter
  including Others, newest/oldest sorting, persisted grid/list mode,
  30-record paging with `loadMore`.
- `lib/ui/home/home_screen.dart`: brand header, search entry, import action,
  OCR summary card with real counts, recent grid, category shortcut chips
  with real counts; shared `ScreenshotTile`.
- `lib/ui/library/library_screen.dart`: header count (filtered total when a
  category is selected, all ready records otherwise), category filter chips,
  sort menu, grid/list toggle, paging button, empty-category and empty-library
  states, list/grid tiles.
- `lib/ui/core/widgets/screenshot_thumbnail.dart`: bounded thumbnail with
  missing-file fallback; `OcrStatusLabel` with icon + text (never color alone).
- `lib/ui/screenshot_details/details_screen.dart`: image preview with tap to
  open the full viewer, missing-file fallback, category change, import date,
  OCR status states (recognized, pending, processing, no-text, failed with
  previously recognized text preserved).
- `lib/ui/screenshot_details/category_selector_sheet.dart`: manual category
  selection saved with manual source.
- `lib/ui/image_viewer/image_viewer_screen.dart`: full image with
  `InteractiveViewer` pinch zoom and pan.
- `lib/app/app_shell.dart`: creates/disposes Home and Library view models,
  links Home category shortcuts to the filtered Library, opens Details.
- `lib/data/services/archive_storage_service.dart`: added `existsSync` for
  synchronous UI existence checks.
- `test/library_test.dart` and `test/support/fake_repository.dart`: view-model
  and widget tests plus fake repository notifications and `addForTest`.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" 60 tests, exit 0 |
| Debug build | `flutter build apk --debug` | Built `app-debug.apk`, exit 0 |

Fixes made during verification:
- Library header now shows the filtered total when a category is selected.
- Home category shortcut test scrolls the chip into view before tapping.
- Details pending status text is shown in the status label and the status
  card; the test now accepts both genuinely rendered occurrences.
- Preview container has a minimum height so the tap target exists before the
  image decodes; the viewer test uses a real temporary PNG and checks that
  `InteractiveViewer` opens.

## Physical-device checks — NOT PERFORMED

- Real thumbnails and full-image zoom/pan of real screenshots: NOT PERFORMED.
- Scrolling performance with large libraries (1,000+ items): NOT PERFORMED.
- Screen reader and large-font checks on device: NOT PERFORMED.

## Notes

- Archive actions (copy, share, delete) and OCR retry are planned for M07 and
  M10.
