# ResiboBai v1.1 — Final physical-device QA checklist (PENDING DEVICE QA)

Status: all items are PENDING DEVICE QA until performed on the owner's phone.
Use synthetic screenshots for any destructive test. Do NOT uninstall the app or
clear app data; keep the existing archive and database.

## Install / upgrade without losing data
1. Keep the current app installed with its existing screenshots/data.
2. Install the new debug build on top (same signing/debug key):
   `adb install -r "10_Application_Source/resibobai/build/app/outputs/flutter-apk/app-debug.apk"`
   Expected: app updates, existing screenshots, favorites, notes, categories,
   tags, settings remain, schema upgrades to v8.
3. If you have no adb, copy the APK to the phone and install it as an update;
   do not uninstall first.
4. Expected on first launch after upgrade: no crash, old screenshots visible,
   new features present.

## Core regression
1. **Rename**: open a screenshot → Rename → save → open Library and Search,
   search the new name. Expected: name persists after restart; Reset name
   restores the filename display.
2. **Categories**: Library shows 12 built-in categories, Others last.
   Category counts match visible items. OCR still respects manual category.
3. **Favorites**: star a screenshot in Details → Home Favorites count
   increases → Library/Search Favorites chip filters correctly → restart
   keeps favorites.
4. **Personal notes**: add a multiline note up to 2,000 characters (counter
   shown), save, search a word from the note; Search shows "Personal note"
   label. Edit and remove note (with confirmation) work; note persists after
   restart; works on a screenshot with no readable text.
5. **Custom categories**: Settings → Manage categories → create, rename,
   duplicate/blank names rejected (case-insensitive), built-in categories have
   no edit/delete. Delete a custom category → confirmation → its screenshots
   move to Others, nothing else lost.
6. **Tags**: create tags, attach up to 20 to one screenshot, remove one,
   duplicate/blank names rejected, 30-char limit; Search by tag and Tag filter
   work; deleting a tag never deletes a screenshot; deleting a screenshot
   removes its tag links only.
7. **Multi-select** (Library): long press enters selection mode, tap toggles,
   count shown, Select all loaded respects 50 limit, Clear/exit work, Android
   back exits selection. Change category, add/remove favorites, share
   (max 10; share sheet opens only when all files exist), delete with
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
10. **Date filters**: in Library and Search choose Today, Last 7 days, This
    month and Custom range. Expected: only screenshots imported in that local
    date range appear; a screenshot imported late on the end date is included.
    Combine with keyword, category, favorite and tag filters; Clear filters
    resets them; invalid custom range is rejected.
11. **Search coverage**: find screenshots by original filename, custom name,
    OCR text, personal note and tag; case-insensitive; literal text;
    pagination ("Load more") works; counts accurate.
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
    Settings, batch bar and dialogs remain usable without clipped text.
    TalkBack reads buttons, chips, selection state, star, tag chips, date chip
    and switch labels.
19. **Reduced motion / performance**: with animations reduced, transitions
    stay usable; scrolling a large library is smooth; no visible memory growth
    after importing and searching repeatedly.

## Bug report template
- Screen / feature:
- Steps: 1) 2) 3)
- Expected:
- Actual (include screenshot or screen recording):
- App version and Android/HyperOS version:
