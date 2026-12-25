# Architecture

Flutter/Dart Material 3 with simplified MVVM. Views render and delegate;
feature ViewModels are `ChangeNotifier` classes that expose immutable UI state
and commands; repositories coordinate authoritative data and business rules;
services handle SQLite, private files, picker, OCR, rules, sharing and deletion.
Constructor injection goes through `AppDependencies`; Home, Library and Search
share one repository/queue. No SQL or native OCR in widgets. Dispose
controllers, listeners, recognizer and DB appropriately. Avoid new frameworks.

## Source layout

Under `10_Application_Source/resibobai/`:
- `lib/main.dart`, `lib/app/`: `app.dart`, `app_dependencies.dart`,
  `app_shell.dart`, and ChangeNotifier view models (`home_view_model.dart`,
  `library_view_model.dart`, `search_view_model.dart`,
  `folder_browser_view_model.dart`, `import_controller.dart`,
  `settings_controller.dart`).
- `lib/core/`: constants (`app_strings.dart`, `app_colors.dart`), theme,
  dimensions, and utilities (`text_normalizer.dart`, `category_rules.dart`,
  `folder_rules.dart`, `search_snippet.dart`, `archive_paths.dart`).
- `lib/data/models/`: `screenshot.dart` (includes legacy category/tag
  metadata), `settings_models.dart`, `folder_models.dart`, `import_models.dart`,
  `import_date_filter.dart`, `recent_search.dart`, `app_enums.dart`.
- `lib/data/repositories/`: `screenshot_repository.dart` (abstract contract),
  `picker_port.dart`, `settings_repository.dart`,
  `search_history_repository.dart`.
- `lib/data/services/`: `resibo_database.dart` (SQLite schema, migrations and
  queries), `archive_storage_service.dart`, `import_service.dart`,
  `duplicate_detector.dart`, `ocr_queue.dart`, `categorizer.dart`,
  `batch_actions_service.dart`, `deletion_service.dart`, `share_port.dart`,
  `startup_reconciler.dart`.
- `lib/ui/`: `core/widgets` (`app_widgets.dart`, `app_search_field.dart`,
  `filter_sheet.dart`, `folder_picker_sheet.dart`, `tonal_controls.dart`,
  `resibobai_wordmark.dart`, `screenshot_thumbnail.dart`), and feature screens
  `onboarding`, `home`, `library` (`library_screen.dart`, `folders_view.dart`),
  `search`, `import`, `screenshot_details` (`details_screen.dart`,
  `category_selector_sheet.dart`), `image_viewer`, `settings`
  (`settings_screen.dart`, `category_name_dialog.dart` reused as the folder
  name dialog).
- `test/`: host tests including `support/fake_repository.dart`,
  `support/test_app.dart`, and real SQLite FFI tests (`m21b_test.dart`,
  `m22_test.dart`). `integration_test/` for device-run tests.

## Navigation and state

`AppShell` uses an `IndexedStack` for Home, Library and Search so each tab
keeps scroll position and filters. Details, Import, Image viewer and Settings
are pushed routes. Library has exactly two views (M23-D): **Screenshots**
(`LibraryViewModel`) and **Folders** (`FolderBrowserViewModel`). The view
state lives in `LibraryViewModel.section` so Home shortcuts always open
Screenshots. Nested navigation (breadcrumbs, Unfiled, Android back) lives
inside Folders view. There is no separate By Category screen.

## Organization (v1.2 / schema v12)

- Nested virtual folders: `folders` table with self-referencing parent and
  nullable `screenshots.folder_id`. Folder changes are metadata only; image
  files never move. Deleting a folder moves direct content to the parent and
  preserves deeper descendants; naming conflicts block changes before any
  write.
- Import destination: `createImporting(folderId)` verifies the folder in the
  same transaction. ImportService/ImportController/ImportProgressScreen carry
  the destination. Library imports into the open folder when in Folders view;
  Home and global Library imports default to Unfiled. Duplicate detection,
  hashing, rollback and OCR are unchanged.
- Batch move: `BatchActionsService.moveToFolder` deduplicates IDs, enforces the
  50-item selection limit, updates in one repository transaction and verifies
  each record is ready and has the requested folder. Unfiled is the picker
  root. Library selection bar exposes Move to folder.
- Filters: one shared sheet (`showFilterSheet`, `FilterValues`) is used by
  Library and Search. It has Category, Folder (All folders, Unfiled, each
  folder path), Include subfolders, Imported date and Favorites only, with
  Apply, Reset and Cancel. Library and Search keep independent filter state.
- Search: `SearchViewModel` keeps query, category, folder/unfiled scope,
  include subfolders, favorites and date filters; results are 30-record pages
  with stale-result protection and de-duplication by screenshot id. Global
  search spans all folders and Unfiled by default; folder scope can include
  descendants and combines with every other filter. Retired custom category
  and tag names remain searchable through legacy metadata columns.
- Retired features (M23-B/M23-C): no custom category management, no tag UI or
  tag filters, no active tag APIs. Former values stay as searchable legacy
  metadata; original `tags`/`screenshot_tags` rows are kept.
- Repository notifies Home/Library/Search/folder view models after committed
  changes, so folder moves, imports and deletions refresh all tabs.

## Testing architecture

Production code is never tested only against mocks: the data layer has real
SQLite coverage through dev-only `sqflite_common_ffi` (`onCreate`, sequential
`onUpgrade`, foreign-key checks, folder constraints, scoped queries and
pagination). UI and view-model tests use `FakeScreenshotRepository`. Native
Android SQLite and physical-device checks remain PENDING DEVICE QA.
