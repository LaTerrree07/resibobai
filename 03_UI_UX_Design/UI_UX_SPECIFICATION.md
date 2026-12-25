# ResiboBai — Phase 3 UI/UX Specification v1.0

**Date:** 25 December 2026 | **Status:** Approved direction; design baseline finalized, implementation authorized only by owner sending master execution prompt.  
**Brand:** Concept C — Resibo Intelligence / C1 Smart Scan | **UI:** Signature UI — Hybrid | **Budget:** ₱0

## 1. Product and scope

Android-first, offline-first screenshot organizer. Core journey: import selected local images → save app-managed copies → recognize text on-device → assign rule-based category → browse/search → open, copy or manage item. Search uses local textual matching, not semantic AI. No account or cloud upload for core features. No paid APIs, trials or required subscriptions. Architecture remains Flutter/Dart, Material 3, simplified MVVM, ChangeNotifier, repository/service layers, SQLite and app-specific image storage with on-device ML Kit OCR; Phase 4 will specify the technical details and verify compatibility.

MVP: manual import, local copies, OCR, content search, automatic category plus manual correction, image viewing, text copying, archive management, and theme choice. Sharing through the Android share sheet and list/grid browsing are part of the Phase 3 design baseline; implementation details and dependencies require Phase 4 verification. Favorites, automatic screenshot monitoring, advanced duplicate detection, custom collections, semantic search, summarization, encrypted vault, backup/restore, widgets and cloud sync are not required MVP features. Do not introduce them without approval.

## 2. Visual source of truth

Use `../02_Branding_and_Assets/BRAND_GUIDELINES.md` v1.1, `../02_Branding_and_Assets/color-tokens.json` and supplied C1 SVGs. English UI, onboarding, notifications, marketing and documentation; only brand name and official tagline remain Bisaya. Preserve user image/OCR text as data. Never substitute colors, fonts, logos or icons without approval.

- Home: Intelligence / search-first. Library: Gallery / content-first. Collections: category shortcuts within Home and Library, not another navigation tab.
- Manrope locally bundled with license (not supplied); Material Rounded glyphs; 4 dp base grid; 16–24 dp screen margins; 16 dp card padding; 12 dp card gap; radius 8/12/16/24 dp; controls 48–52 dp high and touch targets at least 48×48 dp.
- Light background #F8F7FC, dark #12111E; light primary #5943CC, dark #AB9DFF; OCR highlight #9EF1EF with #19182B text. Signature violet #7964ED is brand artwork, not a white-normal-text button surface. Use control outline for essential boundaries and text/icon as well as color for status.
- Use simple tonal surfaces, clear type hierarchy, no heavy shadows or decorative gradients. Native Material 3 transitions; 150–250 ms where useful, respect reduced motion. No artificial progress or delays.

## 3. Information architecture and navigation

Native splash → first-launch onboarding (skippable) → app shell (Home / Library / Search). Subsequent launches skip onboarding after completion/skip. Settings via Home gear; privacy, storage, OCR info, About and licenses are subordinate to Settings. Import launched from Home or Library → native photo picker → processing/results → Library. Any screenshot tile/result → details → full-image viewer, category selector, share sheet or delete confirmation. Category shortcuts open filtered Library. Filters/sort and category selectors may be sheets rather than routes.

Keep three primary tabs with labels, selected indicator and accessible names. Preserve each tab's scroll, filters and search query during normal navigation; Android Back from detail returns to its source, from modal dismisses modal, and from Settings returns Home. Back behavior at root and keyboard handling must be validated against platform conventions; no unexpected app exit or loss of import state.

## 4. Screen-by-screen design contract

| Screen | Layout and actions | Required states |
|---|---|---|
| Splash | C1 icon centered; theme-aware native background; no artificial delay | Cold start, warm start, light/dark |
| Onboarding | Three pages: A home for your screenshots / Find what matters / Your data stays yours; page indicators, Skip, Next, Get started | First launch, skipped, completed, resumed |
| Home | Brand + Settings; Find what matters; prominent search field; Import screenshots; compact real archive/OCR counts; Recently added grid; category shortcuts | Empty, populated, processing, failed/review counts |
| Library | Heading and total; category chips; sort; grid/list toggle; thumbnail cards; import action | Empty archive, empty category, loading, populated, missing file, selection where implemented |
| Import picker | Android system image picker; multiple locally available selections; no unnecessary media access | Cancel, zero selection, unavailable image, selected images |
| Import progress | Actual saved and processed counts; recognition motif; summary and next action | Saving, recognizing, complete, partial failure, storage/copy failure, interrupted |
| Search | Search field, clear action, category chips, result count, thumbnail + contextual OCR snippet with highlighted matching words | Empty query, results, no results, pending OCR, error |
| Details | Image preview, category, import date, OCR status, selectable recognized text, copy action; overflow for archive management; share action | Recognized, pending, no text, failed, missing image |
| Image viewer | Full original imported image, zoom/pan, Back | Loading, loaded, unavailable |
| Category selector | Single-select sheet, current category selected, Save category and dismiss | Unchanged, changed, persistence error |
| Filters / sorting | Category and import-date sort, apply/reset | Active filters, default, no matches |
| Settings | Theme choice Light/Dark/System; local storage, privacy, OCR information, About, licenses | Selected theme, persisted setting, error |
| Privacy / storage | Local archive usage; explain copies, permissions, removal and uninstall consequences; accurate backup policy | Available/unavailable storage data, reviewed privacy text |
| About / licenses | Name, tagline, actual version, license notices | Installed version and bundled license information |

Home layout order: header → headline → prominent search → primary import → compact OCR status → recent images → collections. Library: use two columns on typical phones, expand columns when width permits; no permanent crop to fit thumbnails. Search: prioritize readable result context over large thumbnails. Details: original image and extracted text clearly differentiated; OCR text may be inaccurate. Titles in previews were illustrative; display a sensible actual filename or available label, not invented OCR summaries. Dates in UI must identify whether they are import dates.

## 5. User flows and state rules

**First launch:** onboard or skip → empty Home → import → library/search. No registration or permission request without a relevant user action. Picker cancellation returns without changes.

**Import:** save app-managed image and metadata consistently, then recognize and classify. Copy failure must not create a misleading successful record. OCR failure or no readable text does not remove saved image. Show actual totals and distinguish saved, pending, processing, recognized, no text and failed. Offer retry for failed/interrupted recognition. Foreground processing is the initial approach; persistence/recovery semantics after app termination must be defined in Phase 4 before implementation. Do not claim a background worker exists. Do not expose an import-complete message until its meaning is accurate.

**Search:** trim query, match recognized text and available title/filename locally, use case-insensitive matching where supported, debounce typing, filter by category, display useful matching excerpts; preserve state on return from details. Empty query shows guidance or browse shortcut, not false no-results feedback. If some items remain unrecognized, communicate that their text is not yet searchable. Exact ranking/indexing and Unicode handling are Phase 4 decisions.

**Category correction:** show current category; save explicit choice; reflect change everywhere, including search filters. Manual corrections must not silently revert on OCR retry. Proposed initial categories: Chats, Receipts, Work & Study, Notes, Memes, Others (use consistent names); final rule precedence/handling of ambiguous or unreadable screenshots belongs to Phase 4. No custom categories required.

**Copy/share/delete:** copy extracted text only on request. Share through platform share sheet only on explicit action; do not automatically transmit data. Deletion dialog must explain that the app-managed image, extracted text and related archive information will be removed, original gallery image remains untouched, and deletion cannot be undone (if true in implementation). On failure, report honestly and reconcile file/database consistency; no fake success. Batch selection was proposed; batch destructive operations and duplicate handling need technical scope confirmation before implementation.

## 6. Component states and accessibility

| Component | State treatment |
|---|---|
| Buttons | Enabled primary/secondary/text; visible focus and pressed state; disabled when unavailable; prevent repeated submissions during relevant work |
| Search field | Default, focused with primary outline, filled with clear action, disabled/error when applicable; keyboard remains usable |
| Chips | Selected tonal container, check/label, unselected outline or surface; not color alone |
| Screenshot cards | Loading placeholder, image, missing-image fallback; selected state for supported batch operations; label and category |
| OCR status | Pending, processing, recognized, no readable text, failed; icons plus text, not just colored dots |
| Progress | Determinate only for real known counts; indeterminate otherwise; no simulated percentage |
| Feedback | Snackbar for confirmed success and nonblocking recovery; clear error text and action |
| Sheets/dialogs | Safe-area spacing, clear title and actions, dismiss/back when safe; no hidden destructive effects |

Responsive layouts: adapt to available width and text scaling rather than fixed phone mockup coordinates. Keep controls usable at large system text; no horizontal overflow, clipped labels or obscured input. Use scrollable content, system insets, keyboard handling and screen reader semantics. Aim for WCAG AA contrast (normal text 4.5:1, large text and relevant non-text contrast 3:1); validate real component states, not only token pairs. Use visible focus, accessible touch targets and reduced-motion alternatives. Exact Flutter state-layer opacities can use Material 3 defaults if accessible and consistent; no invented extra colors without review.

## 7. Approved English copy

Use `../02_Branding_and_Assets/BRAND_GUIDELINES.md` section 6 for the master copy. Additional screen strings:

| Context | Headline / action |
|---|---|
| Home | Find what matters. / Search your screenshots / Import screenshots |
| Recent section | Recently added / View all |
| Empty library | Your library is empty. / Import screenshots to get started. |
| Search empty | Search for words inside your screenshots. |
| No matches | No matching screenshots found. / Try another keyword or clear your filters. |
| OCR pending | Waiting for text recognition. |
| OCR processing | Recognizing text… |
| OCR no text | No readable text detected. Your image is still saved. |
| OCR error | Text recognition failed. / Retry text recognition |
| Partial import | Some screenshots need attention. / Review failed items |
| Storage error | Not enough storage. / Free up space and try again. |
| Missing image | Image unavailable. / Back to library |
| Copy | Copy extracted text / Text copied. |
| Category | Change category / Save category |
| Delete | Delete this screenshot? / Cancel / Delete |

Never report success before persistence completes. Avoid absolute privacy, OCR accuracy or speed guarantees. Official tagline is unchanged; ordinary interface labels are English.

## 8. Freebuff acceptance checklist (all untested)

- [ ] C1 and approved color tokens used; local Manrope/license bundled; Material Rounded consistent.
- [ ] English interface, all three themes, persisted theme setting.
- [ ] Navigation and Android Back; return from details preserves origin state.
- [ ] Import multiple local images; cancellation, storage/copy errors handled; restart retains saved records.
- [ ] OCR success, no-text, failure, partial import, interruption and retry are truthful and recoverable.
- [ ] Local text search returns actual matches; category filter and empty query/results work.
- [ ] Category corrections persist and survive OCR retry.
- [ ] Image viewer zooms; text copy and explicit share work; deletion leaves original gallery image intact.
- [ ] Compact/large screens, enlarged system text, keyboard and safe areas, touch target and screen reader checks.
- [ ] Both themes' component contrast and reduced motion checked; no dead-end production controls.
- [ ] Core import-to-search journey verified in airplane mode, including clean-install OCR model availability.
- [ ] Privacy, permissions, backup behavior and storage statements validated; no paid dependencies or unintended network usage.

## 9. Phase 4 handoff and open questions

Phase 3 establishes the approved design baseline, not a functioning app. Phase 4 must specify file/database consistency, schema and search strategy, categorization rules, process interruption/retry, duplicate policy, local backup configuration, compatible packages/minimum Android SDK, data retention and error recovery. Verify official documentation before selecting dependencies; no paid service or architecture changes. Final outlined Manrope wordmark, originality/trademark review, device launcher testing and full accessibility checks remain open. Prior high-fidelity previews are illustrative and are not exported Figma files; this package contains written specifications and original brand assets, not editable screen designs. This file contains design specifications only. Root AGENTS.md and the master execution prompt govern authorization. Phase 4–8 documents supersede unresolved technical details.

## 10. Consolidated scope clarifications
Single-item deletion and sharing required; batch destructive actions and selection are deferred. No emulator. Follow the database, search, OCR and storage contracts in 04_Architecture_and_Database. Persist onboarding and settings through SQLite. All category filters include Others. Do not claim a verified privacy guarantee.

## 11. Implementation update — v1.2 Smart Organization Update (M23)

This section records the M23 consolidation; where the earlier screen table conflicts, this section describes the current app. The visual identity (Signature UI v2, Manrope, C1 branding, Light/Dark/System themes) is unchanged.

- **Home:** brand header with Settings, headline, prominent search entry, Import screenshots, Favorites full-width shortcut, category shortcut chips with real counts and View all categories, Recently added with View all, then the compact archive summary strip. Empty and loading states stay below the shortcuts.
- **Library:** exactly two views, Screenshots and Folders, in one tonal segmented control. Screenshots has one compact toolbar: result count, sort, grid/list toggle and one Filter button. Folders keeps nested folder navigation, breadcrumbs, Unfiled, folder actions and context-aware import. No category/favorites browsing chips and no separate By Category view.
- **Search:** search field, one Filter button and results. Inline category, tag, date, favorites, clear-filters, folder-scope and include-subfolders chips are removed. Result cards show the folder path or Unfiled and legacy labels "Previous category" and "Previous tag" when matched.
- **Shared filters:** Library and Search open the same filter sheet with Category, Folder (All folders, Unfiled, each folder path), Include subfolders, Imported date and Favorites only. Apply, Reset and Cancel. Single-choice rows use tonal pill controls without checkmarks; Include subfolders is disabled unless a specific folder is selected.
- **Details:** image, View full image, name with Favorite and Rename, one compact Category/Folder/Imported card (Change category, Move to folder, Remove from folder), OCR status, Personal note, Recognized text, then Copy extracted text and Share. No Tags section; category selector has only the eight built-ins and no New category.
- **Settings:** Appearance (Light/Dark/System), Archive, Search history, Privacy and intelligence, Text recognition, About and licenses. No Manage categories or Manage tags entries.
- **Retired data:** custom category names and tag names remain searchable as legacy metadata; former custom-category screenshots move to Others and used custom categories get a Migrated categories folder. No screenshot, note, OCR text, favorite, file or existing tag row is deleted.
