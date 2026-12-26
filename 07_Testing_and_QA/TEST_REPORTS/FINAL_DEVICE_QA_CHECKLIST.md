# ResiboBai v1.2 — Final physical-device QA checklist (PENDING DEVICE QA)

Status: all items are PENDING DEVICE QA until performed on the owner's phone.
Use synthetic screenshots for any destructive test. Do NOT uninstall the app or
clear app data; keep the existing archive and database.
Current host schema: **v12**. Host tests pass; native Android SQLite upgrade,
UI visuals, TalkBack and gestures are still unverified on a device.

## Install / upgrade without losing data
1. Keep the current app installed with its existing screenshots/data.
2. Install the new debug build on top (same signing/debug key):
   `adb install -r "10_Application_Source/resibobai/build/app/outputs/flutter-apk/app-debug.apk"`
   Expected: app updates and the schema upgrades to v12. Existing screenshots,
   favorites, notes, folders, settings, legacy custom category names and legacy
   tag names remain. No screenshot, image file, note, OCR text or favorite is
   deleted.
3. If you have no adb, copy the APK to the phone and install it as an update;
   do not uninstall first.
4. Expected on first launch after upgrade: no crash, old screenshots visible,
   new v1.2 layouts visible. Former custom-category screenshots appear in
   Others with manual category; those that were Unfiled and used a custom
   category are inside **Migrated categories** folders; existing folder
   assignments are unchanged. Original `tags`/`screenshot_tags` rows stay.
5. For v8/v9/v10/v11 data: confirm the archive opens with no crash and all
   usable data is present. For fresh install: schema v12 is created with the
   eight built-ins and no custom categories/tags.

## Core regression
1. **Rename**: open a screenshot → Rename → save → open Library and Search,
   search the new name. Expected: name persists after restart; Reset name
   restores the filename display.
2. **Categories**: Library shows the 8 built-in categories only (Chats,
   Receipts, Work & Study, Notes, Gaming, Shopping, Social Media, Others).
   Category counts match visible items. OCR still respects manual category.
   Removed built-in categories and former custom categories appear in Others
   and stay manual. Settings has no Manage categories entry; Details category
   sheet has only eight options and Save category, with no New category.
3. **Search former category**: search a word from a former custom category
   name → matching screenshots appear with the "Previous category" label.
4. **Favorites**: star a screenshot in Details → Home Favorites count
   increases → Library/Search Favorites only filter in the shared filter sheet
   works → restart keeps favorites.
5. **Personal notes**: add a multiline note up to 2,000 characters (counter
   shown), save, search a word from the note; Search shows "Personal note"
   label. Edit and remove note (with confirmation) work; note persists after
   restart; works on a screenshot with no readable text.
6. **Retired custom tags**: no Tags section in Details, no Manage tags in
   Settings, no tag chips or tag filter. Search a former tag name → matching
   screenshots appear with the "Previous tag" label. Existing tag rows and
   links are untouched; deleting a screenshot never touches image files from
   other screenshots.
7. **Multi-select** (Library Screenshots): long press enters selection mode,
   tap toggles, count shown, Select all loaded respects 50 limit, Clear/exit
   work, Android back exits selection. Change category, add/remove favorites,
   share (max 10; share sheet opens only when all files exist), delete with
   confirmation showing exact count. Gallery originals remain untouched.
   Partial failures report counts.
8. **Duplicate import**: export/copy one synthetic image twice under two
   names → import both together. Expected: Saved 1, Duplicates skipped 1; no
   extra archive file or OCR row. Import the same image again later → skipped.
   Two different images with the same filename → both saved.
9. **Recent searches**: Settings → Search history is OFF by default. Turn on,
   submit searches, see Recent searches on the Search idle screen; tap one to
   repeat; remove one; Clear all; max 20 unique entries, repeated search moves
   to top. Turn off → stored history cleared and section hidden. Restart keeps
   the setting.
10. **Shared filters (Library and Search)**: each screen shows one Filter
    button and no inline filter chips. Open it: Category, Folder (All folders,
    Unfiled, each folder path), Include subfolders, Imported date and Favorites
    only. Include subfolders is disabled for All folders and Unfiled. Choose
    Today, Last 7 days, This month and Custom range; a screenshot imported late
    on the end date is included; an invalid range is rejected. Combine
    filters, choose Apply → results match and the sheet closes. Cancel discards
    changes; Reset clears the draft but Apply is required. Restart keeps
    theme/view/sort settings; filters are per screen and reset safely when a
    folder is gone.
11. **Search coverage**: find screenshots by original filename, custom name,
    OCR text, personal note, former category and former tag; case-insensitive;
    literal text; pagination ("Load more") works; counts accurate; no duplicate
    results.
12. **OCR offline**: turn airplane mode ON, import new synthetic screenshots →
    OCR completes on-device; recognized text searchable; pending/failed counts
    correct; retry failed OCR works.
13. **Native photo picker**: use the system photo picker; cancel returns Home
    with no changes; lost-data recovery does not duplicate imports.
14. **Share**: share a single screenshot and a batch; system share sheet
    receives the images; cancel is handled; sharing more than 10 is refused.
15. **Delete**: delete one screenshot (confirm) → archive file removed, gallery
    original still exists; interrupted delete completes on next start.
16. **Restart persistence**: force-stop and reopen → all data and settings
    remain (theme, view mode, sort, search history setting).
17. **Themes**: Light, Dark, System look correct; violet/cyan branding and C1
    logo intact; Manrope font renders.
18. **Accessibility**: 2x font scale — Home, Library, Search, Details,
    Settings, filter sheet, batch bar and dialogs remain usable without clipped
    text or horizontal overflow. TalkBack reads buttons, tonal single-choice
    states, folder action menus, star, filter sheet controls and switch labels.
    Touch targets are at least 48 dp.
19. **Reduced motion / performance**: with animations reduced, transitions
    stay usable; scrolling a large library is smooth; no visible memory growth
    after importing and searching repeatedly.

## v1.2 Smart Organization Update (M21–M23) — PENDING DEVICE QA
1. **Nested folders**: Library → Folders → New folder; open a folder, create a
   subfolder, rename and move it. Expected: breadcrumbs show the path; Android
   back returns one level up; five levels allowed, sixth refused; duplicate
   sibling names (case-insensitive) refused; Unfiled card and view work.
2. **Library views**: Library shows only Screenshots and Folders in one tonal
   segmented control. Screenshots has one compact toolbar: result count, sort,
   grid/list toggle and one Filter button. No All screenshots/category/favorites
   browsing chips, no By Category view and no separate date/tag/folder cards.
3. **Folder counts**: folder cards show direct and including-subfolders counts
   that match the screenshots visible inside; Unfiled count is accurate.
4. **Screenshot folder actions**: Details shows one compact card with Category
   (Change category), Folder (Unfiled or full path, Move to folder, Remove from
   folder when filed) and Imported date. Move to folder opens the nested picker
   with visible destination; New folder here works; Remove from folder returns
   it to Unfiled. Screenshot image path, favorite, note, category and OCR text
   stay unchanged. Details order: image, name with Favorite/Rename, compact
   card, OCR status, Personal note, Recognized text, Copy text/Share.
5. **Home priority and shortcuts**: Home order is header, headline, search,
   Import screenshots, Favorites shortcut, category shortcuts and View all
   categories, Recently added and View all, then archive summary. Favorites
   and category shortcuts open Library → Screenshots with the matching filter
   applied and visible in the filter sheet (even if Library was last on
   Folders).
6. **Import into folder**: with Folders view open inside a folder, tap import
   and pick an image → new screenshot appears in that folder. Import from
   Home or Screenshots view → new screenshot is Unfiled. Duplicate import is
   still skipped and the existing record keeps its folder.
7. **Batch move**: long-press to select screenshots in Screenshots view → Move
   to folder → pick a folder → all selected items move there with an accurate
   count snackbar. Repeat and choose Unfiled at the picker root. More than 50
   items cannot be selected. Folder changes do not alter OCR, categories,
   retry, favorites, notes, duplicate detection or gallery originals.
8. **Folder move and delete safety**: moving a folder into itself/a descendant
   is blocked; destination name conflicts are reported before any change.
   Deleting a folder explains where direct screenshots and subfolders go;
   after confirm, direct screenshots move to the parent (or Unfiled for a root
   folder), direct subfolders move to the parent (or top level), deeper
   descendants and all files remain.
9. **Folder-scoped search**: Search's Filter sheet lists All folders, Unfiled
   and every folder path. All folders finds matches in every folder and
   Unfiled. One folder matches direct screenshots only; Include subfolders
   adds nested results. Result cards show the folder path (for example
   `Work > Receipts`) or Unfiled. Combine with category, favorites, date and
   query; Reset needs Apply; Load more keeps the scope. Legacy category/tag
   metadata still matches in and outside folder scope.
10. **2x font and TalkBack**: Home, Library (both views), Search, Details,
    Settings, filter sheet, folder cards, folder picker and batch bar remain
    usable at 2x font in Light, Dark and System themes; TalkBack reads folder
    actions, tonal choices, filter controls and batch tooltips.
11. **Import recovery/OCR regression**: duplicate detection, lost picker
    result recovery, offline OCR, retry OCR and share/delete batch actions
    still work after folder operations and after the v12 upgrade.

## Notes
- Actual host checks and known limitations are in
  `07_Testing_and_QA/TEST_REPORTS/M23H_TEST_REPORT.md`.
- This app remains a debug build for local testing. No release, signing or
  publication step is approved.

## Bug report template
- Screen / feature:
- Steps: 1) 2) 3)
- Expected:
- Actual (include screenshot or screen recording):
- App version and Android/HyperOS version:

## M24 Premium UI/UX refinement (Signature UI v3) — PENDING DEVICE QA
1. **Themes**: Light, Dark and System render Signature UI v3 surfaces with
   approved violet/cyan branding and Manrope. Cards have subtle borders; no
   clipped text or missing icons.
2. **Home**: Favorites is a tonal shortcut; six category shortcuts and View all
   categories are tiles with icon, label and count; tapping each opens
   Library → Screenshots with the correct filter. Archive summary shows the
   exact screenshot count and OCR summary.
3. **Library**: exactly Screenshots and Folders; Filter sits beside the view
   switch; count, sort (vertical swap icon), grid/list toggle are on one row.
   Grid tiles have equal heights, single-line titles, category + OCR status and
   a favorite star overlay. List view keeps 72 dp thumbnails.
4. **Folders**: breadcrumb and New folder/New subfolder share one row on
   normal text; at 2x text or narrow width they stack. Recursive count line
   shows only when the folder has subfolders. All folder actions work.
5. **Search**: Filter button sits beside the search field; results show an
   inline star for favorites and dot-separated category · folder · date with
   the OCR status icon. Shared filter sheet still applies filters.
6. **Details**: image preview shows a 48 dp View full image overlay chip that
   opens the viewer; tapping the image still opens the viewer. Metadata card
   shows Category, Folder (with Move/Remove actions) and Imported date with
   compact text actions; note edit is a compact action; Copy text and Share
   remain; Delete uses the shared confirmation dialog.
7. **Sheets**: All categories, Change category and Category selector have a
   title and close icon; Folder picker has the same header; Filter sheet has
   Reset and bottom Cancel/Apply. Tonal choices show selected state without
   checkmarks and keep 48 dp targets.
8. **Settings / onboarding / import**: theme rows are not nested in a card;
   section spacing is even. Onboarding dots and illustration render correctly.
   Import progress and success icon tiles match the 64 dp empty-state style.
9. **Accessibility**: TalkBack reads Home shortcut labels (for example
   "Chats, 0 screenshots"), tonal selected states, filter controls and folder
   actions. 2x text across all three themes has no overflow; touch targets are
   at least 48 dp.
10. **Reduced motion**: with system animations off, tonal selections, filter
    pills and onboarding dots change without animation.

## M25-M29 release preparation (PENDING DEVICE QA)
1. **Version**: Settings > About shows 1.0.0 (build 1); launcher label is
   ResiboBai.
2. **Release build**: install the signed APK (once a keystore exists); verify
   OCR, import, search and folders work under R8 minification.
3. **Beta install/update**: install over an existing v0.x debug build; data
   preserved; no crash.
4. **Documentation**: README renders badges; changelog and release notes present.
