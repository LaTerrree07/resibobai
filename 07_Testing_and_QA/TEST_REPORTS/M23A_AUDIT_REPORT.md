# M23-A — Feature consolidation and UI/UX audit

Date: 2026-12-25
Status: Host review of source at commit `a1874a3` (M22). No code changes in
this audit milestone. Device UI remains PENDING DEVICE QA.

Scope: inspect the actual implementation for redundant controls, duplicate
tabs, conflicting navigation states, duplicated results, unnecessary queries
and overlapping features before the M23-B…M23-H refinements.

## 1. Duplicate and overlapping filter controls

- Library has an inline horizontal `FilterChip` row: Favorites, Tag
  (`TagFilterChip`), Date (`DateFilterChip`), Clear filters, All categories,
  and one chip per category.
- Search has a second, different inline chip row: Tag, Date, Clear filters,
  Favorites, All categories, category chips, All folders
  (`_pickFolderScope` sheet) and Include subfolders.
- Each filter opens its own separate sheet or applies immediately:
  `DateFilterChip` owns a date sheet, `TagFilterChip` owns a tag sheet,
  Search owns a folder scope sheet, categories are inline chips. The same
  state exists twice (`LibraryViewModel` and `SearchViewModel`) with slightly
  different behavior.
- Plan (M23-F): one shared filter sheet used by Library and Search with
  Category, Folder, Include subfolders, Imported date and Favorites only, with
  Apply, Reset and Cancel. Remove inline chip rows and tag filter chip.
  Remove By Category as any separate browsing surface; keep Home category
  shortcuts that open Library → Screenshots with the category filter applied.

## 2. Redundant browsing surfaces and Library tabs

- Library currently shows a view toggle (`All screenshots` / `Folders`),
  followed by filter chips including All categories, per-category chips and
  Favorites, which imitate separate browsing tabs on top of the screenshots
  list.
- Plan (M23-D): exactly two primary Library views, **Screenshots** and
  **Folders**. One compact toolbar with result count, sort menu, grid/list
  toggle and a single filter button. Keep nested folder navigation,
  breadcrumbs, Unfiled, batch actions and context-aware import. Remove the
  separate Favorites/category browsing chips.

## 3. Custom category creation and management

- Settings → Manage categories (`ManageCategoriesScreen`) with add, rename
  and delete.
- Details → Change category sheet (`CategorySelectorSheet`) has a
  "New category" action.
- Repository/database: `createCategory`, `renameCategory`, `deleteCategory`,
  `countForCategory`; UI category chips and sheets load categories from the
  database; Home loads categories from the database.
- Plan (M23-B): keep only the eight built-in categories and manual category
  correction. Remove custom category creation/management UI and active APIs.
  Add a schema migration that moves screenshots in custom categories to
  Others and stores the former custom category name as searchable legacy
  metadata; create/migrate virtual folders under **Migrated categories** for
  former custom categories where needed without overwriting existing folders
  or changing existing folder assignments. Never delete screenshots.

## 4. Custom tags

- Details → Tags section with `TagSelectorSheet` (search, create, attach,
  detach) and `TagChip`.
- Settings → Manage tags (`ManageTagsScreen`).
- Library and Search → `TagFilterChip`; view models keep `selectedTagId`
  and load `repository.tags()` on every refresh/search.
- Repository/database tag CRUD and tag search matching
  (`_hasTagMatch`, SQL tag subquery).
- Plan (M23-C): remove tag creation, management, chips, sections and filters.
  Preserve existing tag names and associations as searchable legacy metadata
  (schema migration into legacy metadata columns, original tables kept
  untouched). Remove obsolete active tag UI and APIs while keeping the legacy
  search path. Personal notes are not modified.

## 5. Navigation and state conflicts

- `AppShell._openCategory` and `_openFavorites` switch to the Library tab and
  change `LibraryViewModel` filters, but do not force the Library view to
  Screenshots. If the user was last in Folders view, the category/favorites
  filter is applied to a hidden view and the visible screen does not reflect
  the action.
- Library view switching exits selection mode; selection mode is only
  available in the screenshots view, not in Folders.
- Duplicate result sources: Search and Library each keep independent filter
  state; clearing one does not clear the other (expected), but two filter
  surfaces make active state hard to see.
- Plan (M23-D/M23-F): Home category shortcut and Favorites open Library →
  Screenshots with the corresponding filter sheet state applied. Fix back
  navigation expectations, keep selection exit handling, and ensure stale
  filters reset when the underlying category/folder disappears.

## 6. Unnecessary or repeated queries

- `HomeViewModel.refresh` calls `ocrStatusCounts`, `readyScreenshots`,
  `categoryCounts`, `categories` and `countReady(favoritesOnly: true)` on
  every repository change. Categories are now constant built-ins.
- `LibraryViewModel.refresh` calls `categories`, `tags`, `readyScreenshots`,
  `countReady`, `countReady()` and `categoryCounts`; it also loads tags and
  categories even when filters do not use them.
- `SearchViewModel._refreshPendingOnly` and `_search` both reload categories,
  tags, folders and OCR counts; folder list is reloaded on every query.
- Plan (M23-B/C/D/F): drop category-database and tag loads from view models
  (use built-in seeds / remove tag filters), avoid duplicate count queries,
  load folders only for the filter sheet and folder scope validation, and
  keep repository notifications for committed changes.

## 7. Inconsistent selected-state styling

- Single-choice controls use mixed styles: Material `ChoiceChip`/`FilterChip`
  checkmarks (Library view toggle, filters), radio icons plus check icons and
  `selectedTileColor` (Details category sheet, Date sheet), `ThemeOption`
  `ListTile` with `check_circle` and `circle_outlined` (Settings), and action
  chips (Home).
- Plan (M23-E): add one tonal segmented control for the Library view switch
  and one tonal single-choice row widget for category selectors, appearance
  options, date presets and folder scope lists. Soft selected backgrounds,
  rounded containers, emphasized typography, subtle transitions, no
  redundant checkmarks on single-choice items; keep checkmarks for real
  multi-selection and success feedback. Preserve semantics and 48 dp targets.

## 8. Screen priority and simplification

- Home order: wordmark/settings, headline/subtitle, search, import, OCR
  summary strip, recent screenshots, categories shortcuts. Plan (M23-G):
  prioritize search, import, favorites, category shortcuts and recent
  screenshots; move or compact the summary strip.
- Details order: image, title/favorite/rename, OCR status, category+import
  date card, extracted text, personal note, tags, copy/share, folder card at
  the end. Plan (M23-G): image, name, favorite action, compact
  category/folder section, personal note, extracted text, essential actions;
  remove the Tags section; place folder actions next to category.
- Settings entries: Manage categories and Manage tags cards. Plan (M23-G):
  remove both entries; keep Appearance (modernized tonal options), Archive,
  Search history, Privacy and intelligence, About and licenses.
- Preserve Signature UI v2, Manrope, branding, all three themes and 48 dp
  touch targets.

## 9. Dead code and legacy preservation planned

- Remove obsolete widgets/screens after UI replacement: `TagFilterChip`,
  `TagSelectorSheet`, `ManageCategoriesScreen`, `ManageTagsScreen` and the
  category "New category" action in `CategorySelectorSheet`.
- Remove obsolete repository APIs for custom categories and tags after
  migration and search paths no longer need them, while keeping legacy
  metadata columns and legacy search matching required by M23-B/C.
- Update tests, documentation (`ARCHITECTURE.md`, `DATABASE_SCHEMA.md`,
  `CATEGORIZATION_RULES.md`, `SEARCH_ENGINE.md`, UI docs where relevant),
  progress and `FINAL_DEVICE_QA_CHECKLIST.md` in their milestones.
