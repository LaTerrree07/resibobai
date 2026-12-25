# ResiboBai — Signature UI v2

**Document:** M13 UI/UX Modernization Specification v0.1  
**Status:** Proposed for owner review; not implementation authorization  
**Target:** Android, physical-device testing only  
**Workspace:** `C:\Projects\ResiboBai`  
**App source:** `10_Application_Source/resibobai/`  
**Suggested project location:** `03_UI_UX_Design/SIGNATURE_UI_V2.md`

## 1. Objective and boundaries

Modern Productive Minimalism: an editorial, search-first productivity app with restrained violet actions, cyan intelligence accents, generous spacing and a genuine screenshot archive. The brand name and tagline remain ResiboBai and “Naay resibo, walay lusot.” All other UI copy is professional English.

Preserve the approved C1 Smart Scan logo, Manrope and its OFL notice, Material 3, Home/Library/Search navigation, Settings access from Home, and the existing functional contracts. The baseline is the reported M00–M11 implementation, not an independently verified device audit. The screen concepts below are proposed layouts, not screenshots of the current implementation.

No database migration, OCR or categorization algorithm change, new permission, network service, paid tool, state-management rewrite, emulator, new feature, or APK publication. No changes to the existing archive, backup protections, privacy rules, or original gallery images. Do not change the app ID, launcher logo or native splash solely for aesthetics. Keep the existing Flutter SDK and dependencies unless separately approved. No favorites, recent search history, semantic search, auto-import, bulk deletion, custom collections or other additions in M13. Preserve any already implemented behavior rather than silently remove it. If existing functionality differs from a proposed layout, document the difference and resolve it within existing functionality or request approval.

## 2. Design tokens

Use the existing approved color token file as the source of truth. The following are the approved semantic baseline, not new brand colors. Verify the repository's actual token definitions before implementation; report any discrepancy rather than silently changing them.

| Role | Light | Dark |
|---|---|---|
| Background | #F8F7FC | #12111E |
| Surface | #FFFFFF | #201F31 |
| Surface variant | #F0EDF7 | #29273C |
| Primary | #5943CC | #AB9DFF |
| On primary | #FFFFFF | #19182B |
| Primary container | #EAE5FF | #30294F |
| On primary container | #242239 | #F0EDF9 |
| Text | #242239 | #F0EDF9 |
| Secondary text | #625F76 | #B8B5CC |
| Divider | #DDD9E9 | #37354A |
| Outline | #827D99 | #77748B |
| Intelligence accent | #9EF1EF | #9EF1EF |
| On intelligence accent | #19182B | #19182B |
| Success | #267348 | #85D5A1 |
| Warning | #8A590A | #F4C66B |
| Error | #B3261E | #FFB4AB |
| Information | #245F9E | #9CCBFF |

Brand violet #7964ED is a decorative/identity color; use semantic primary/on-primary pairs for interactive text and buttons. Cyan is reserved for text matches, recognition/insight accents and limited illustration details. Never use pale cyan text on white. Do not encode status by color alone. Existing category accents may be used sparingly for icons. Avoid gradients, glass effects, strong shadows, arbitrary extra colors, and fixed color literals scattered across screens. Use semantic theme roles in widgets.

### Typography (Manrope; logical pixels/sp)

Proposed scale; use responsive text scaling, not hard heights. Line height is a multiplier, weight numeric.

| Role | Size | Weight | Line height |
|---|---:|---:|---:|
| Home hero | 32 | 700 | 1.15 |
| Page title | 28 | 700 | 1.2 |
| Section heading | 20 | 700 | 1.3 |
| Card title | 16 | 600 | 1.35 |
| Body | 14 | 400–500 | 1.5 |
| Button/label | 14 | 600 | 1.35 |
| Metadata | 12 | 500 | 1.4 |

Use sentence case, restrained weight variations, and one primary headline per screen. Avoid tiny all-caps metadata. Numbers may use tabular figures where supported. Do not force text to fit by shrinking accessibility-scaled type.

### Layout and components

- 4dp spacing base; use 4/8/12/16/20/24/32dp rhythm. Screen horizontal padding 20dp on standard phones, 16dp on narrow widths; 24dp or more for major section gaps, 12dp between related elements. Keep safe areas and keyboard insets.
- Radii: 8dp small elements, 12dp controls, 16dp cards, 24dp hero/sheets as appropriate. Rounded pill category chips only where useful. One-pixel semantic dividers; subtle elevation only for genuine overlays.
- Primary filled button min height 52dp, secondary tonal/outlined min 48dp, icon-only touch area min 48x48dp, icon artwork 20–24dp. Buttons expand with large text. Use a coherent Material rounded icon set without introducing icon packages.
- Search entry is prominent, about 56dp minimum height, with clear action when nonempty and accessible label. Primary action is obvious; destructive actions do not compete with it.
- Archive thumbnails preserve the entire source image in a consistent preview frame (contain, never destructive crop); details/viewer show the original image. Use bounded decode sizing in thumbnail views, lazy loading, and missing-image fallback.
- Navigation: Material 3 bottom bar with three labeled destinations (Home, Library, Search), subtle selected indicator, visible text labels, preserved tab state. No navigation restructure. Bottom bars/sheets must not overlap system navigation or the keyboard.
- Motion: 150–250ms for local transitions, no forced splash delay, no perpetual decorative animations; respect reduced motion. Real progress uses actual counts, indeterminate only for genuinely unknown duration. Avoid skeleton shimmer when content is already available locally.

## 3. Screen specifications

### 3.1 Home — Intelligence overview

Order: compact brand/header with Settings action; hero “Find what matters.” and short supporting sentence; prominent search entry that opens existing Search destination and focuses input; filled “Import screenshots” button; compact data summary (saved count and recognized count, derived from actual repository state); “Recently added” section with “View all” leading to Library; “Categories” shortcuts for the six existing categories including Others.

Use one unified stats strip rather than multiple decorative KPI cards. Recent thumbnails are a two-column layout where width permits; do not fetch full OCR text for the grid. Category shortcuts may wrap or scroll with accessible labels; no duplicated navigation. Empty archive replaces recent previews with useful guidance and keeps the main import action obvious. On a compact or enlarged-text screen, sections flow in a scroll view rather than compressing or overflowing. No fabricated counts, recommendations or recent items.

### 3.2 Library — Visual archive

Page title “Library”, actual item count, accessible import action. Next: category filter chips (All, Chats, Receipts, Work & Study, Notes, Memes, Others), then sort and grid/list controls with clear selected states. Preserve existing sort behavior (newest first default), selected category, view mode, scrolling and paging. Use two columns on typical phone widths, one where enlarged text or available width requires; list mode provides thumbnail and compact metadata. Cards use a stable preview frame, restrained category label, import date where useful, and compact OCR status only when useful; do not overlay essential content on the image. Use neutral surface and low-contrast borders. Never hide a pending/failed/no-text record simply because it lacks OCR. Distinguish empty archive from empty category. Preserve missing-file fallback. Do not add selection or bulk actions unless they already exist and are authorized.

### 3.3 Search — Content retrieval

Page title “Search”; focused query field with search icon, clear affordance, category filters, and truthful result count. Use the existing 300ms debounce, literal matching, normalized original filename/OCR text, pagination and stale-query protection unchanged. On Home entry, focus query when appropriate; do not automatically summon keyboard on every tab revisit. Result layout: thumbnail on leading edge, title/filename or existing display label, category and date, one or two readable lines of contextual OCR snippet; cyan highlight on dark ink for actual matches only. If normalized text cannot be mapped reliably, show unhighlighted snippet; filename-only matches may show filename without claiming OCR hit. Preserve query/filter/scroll on back from Details. Empty query: “Search your screenshots.” and example hint using fictional keywords, not fake results. No match: “No matching screenshots found.” with clear filter/query actions. Pending OCR note uses real data. Distinguish loading and errors. No recent-search feature or semantic claims.

### 3.4 Screenshot Details — Image first

Top bar with Back and descriptive title; large neutral preview frame preserving aspect ratio, clear “View full image” affordance; existing image viewer opens with pinch/zoom/pan. Below, show category and change-category control, import date, recognition status, and extracted-text section. Make Copy (only when actual text exists) and Share easy to reach via labeled actions; keep Delete separate, with explicit confirmation and wording that only the archive copy and associated extracted data are removed, not the original gallery image. Use flexible Wrap/layout at large text sizes. OCR text remains original and selectable/copyable according to existing behavior; preserve retry controls for failed recognition, and distinguish no-text/pending/failed/missing-file. Do not show an invented summary or edit the source OCR text. Keep category correction persisted and protected against retries. Use existing native share sheet only on explicit action.

### 3.5 Full-screen image viewer

Use neutral dark canvas (image viewing role), top back affordance, original image with existing zoom/pan, appropriate safe areas, accessible control labels and reset affordance only if already supported. Preserve zoom behavior and missing-image handling. Do not permanently crop, recompress or change archive files. Back returns to the original details context.

### 3.6 Import and OCR processing

Use existing Android system Photo Picker rather than redesign it. After selection, present calm progress screen: icon/illustration using existing brand geometry, heading “Importing screenshots…” or “Recognizing text…” reflecting actual stage, truthful saved/processed/pending/no-text/failed counts, determinate progress when total known. Separate save failures from OCR failures. Do not show 100% until relevant work actually completes. Completion action “View library”; partial completion provides route to review failed items or existing retry control without implying unsaved files were saved. Preserve cancel/recovery behavior already implemented; do not add background worker or change import semantics. Progress remains usable with large fonts and native system interruptions.

### 3.7 Settings — Grouped controls

Page title “Settings”; use clear grouped surface sections: Appearance (Light/Dark/System, existing persisted setting); Archive (real storage usage/count and unavailable state); Privacy & intelligence (accurate local OCR and privacy explanations, OCR information); About (app name/version and licenses). Use leading icons only when helpful, trailing value/chevron to indicate controls, legible supporting text. No profile/account panel, fake cloud sync controls, toggle for a non-existent capability or stronger privacy claim than verified. Preserve license attribution and version from existing source. Keep navigation and selections accessible.

### 3.8 Onboarding and native splash

Retain the skippable existing three-page flow: (1) “Keep what matters.” screenshot organization, (2) “Find it in seconds.” text search, (3) “Your archive, on your device.” local processing (avoid unmeasured speed guarantees in claims; headline may instead be “Find it by text.”). Use final preferred copy “Find it by text.” for page 2. Simple branded geometric illustration from existing assets, one headline and concise explanation, page indicator with semantics, clear Next/Get started and Skip. Persist completion as before. No new permissions requested by onboarding. Do not change the native splash artwork or introduce an artificial delay.

## 4. Interaction states and feedback

Every data screen has distinct loading, empty, populated, and recoverable error states. Screen copy explains next action. Use concise, factual Snackbar feedback such as “Text copied.” or “Screenshot removed from archive.” only when the actual operation succeeds; failures explain recovery where possible. Prevent duplicate operations while in flight. Use existing error handling and state management, with no changes to persistence or domain behavior. Confirmation for deletion remains mandatory. Category sheet uses existing six options, marks current selection with icon/text, closes on successful update according to existing behavior. Avoid stacking dialogs/sheets.

## 5. Responsive and accessibility rules

Use available layout width and text scale, not fixed phone model sizes. Test narrow logical width (e.g. 320dp), typical widths (360/400dp), wider widths, keyboard-visible state, and landscape where supported. Test default and 2x text scale plus physical Android font setting. Use 48dp targets, WCAG AA contrast targets (4.5:1 normal text, 3:1 large), semantic labels, TalkBack reading order, focus, reduced motion, and system bar insets. Do not disable text scaling or hide actions to pass tests. Wrap chips and action rows or scroll where appropriate. Ensure large text remains reachable. Keep the application English-only except official name/tagline.

## 6. M13 execution sequence (proposed, not yet authorized)

A. Capture baseline screenshots in light/dark mode on the existing phone with synthetic data; note real UX issues and compare against existing design docs. Record Git HEAD and ensure no unrelated uncommitted changes. Baseline native feature checks if owner available.  
B. Refine shared theme/component tokens and reusable UI elements first; preserve semantics and existing brand assets.  
C. Modernize Home, Library, Search, Details/viewer.  
D. Polish import/progress, Settings, onboarding, error/empty/loading states.  
E. Update and extend widget/accessibility tests without weakening legitimate assertions. Run analysis, host tests, Android debug build, physical-device visual/functional checks. Compare before/after images; report limitations.  
F. Commit reviewed coherent checkpoints to `develop` and push under existing authorized Git policy only after owner authorizes M13 implementation. Do not merge into main, publish, or make paid purchases.

## 7. Acceptance criteria

- Current C1 logo, approved colors, Manrope, and light/dark/system themes retained; no new visual identity.
- Consistent spacing, typography, iconography, button hierarchy, and surface treatments across screens; one clear primary action per screen where applicable.
- Home search entry, import, category shortcuts and all existing navigation actions work; real data displayed, no fake records or counters.
- Library preserves grid/list, category filter, sort, paging and scroll behavior. Search preserves literal matching, real highlights, debounce, stale protection, filtering and query state. Details preserves full image, category correction, OCR state/retry, copy/share/delete semantics.
- Import, SQLite storage, OCR, classifier, and archive behavior unchanged; no lost archive data or gallery deletion regressions. Test native behavior using disposable synthetic files only.
- All existing applicable tests pass (prior reported baseline: 111); new/updated tests cover visual changes, large-text layouts, semantics and critical interactions. Run `flutter analyze`, `flutter test`, `flutter build apk --debug` in application source directory. Report actual outcomes, not assumed pass counts.
- No clipping or unreachable controls at tested widths, 2x text and keyboard-visible states. Verify TalkBack, contrast and safe areas on physical Android where available. No emulator.
- Real phone smoke test: fresh launch, theme switch, import synthetic screenshots, offline OCR (disconnect Wi-Fi/data after install, launch app standalone because wireless debugging disconnects), classification, search, details, copy/share/delete, persistence after restart. Do not clear existing real archive data. Test results unavailable must be marked NOT PERFORMED.
- Before/after evidence in both themes with synthetic content. No significant performance regression; compare on same phone/profile configuration where practical. Do not invent numbers.
- No new dependencies, backend, permissions, paid service, signing, release, main merge or force push. Any exception needs owner approval. M13 is not release authorization.

## 8. Deliverables and approval

Proposed documentation file: `03_UI_UX_Design/SIGNATURE_UI_V2.md`. Implementation prompt to be prepared after owner reviews visual direction. Future implementation report should list changed files, commit IDs, actual checks, screenshots, regressions, pending device checks and any deviations. No application code was modified by creating this specification.

Design assumptions: existing three-tab shell is retained; two-column standard-width grid and typography/spacing refinements are proposed; exact current screen composition has not been visually audited. Device QA from M00–M11 was pending in the last supplied audit, although the owner subsequently reported launching the app on a connected Android phone. Core native features are not independently verified. Review actual screenshots and existing code before applying this specification; do not treat conceptual layouts as measured results or invent new functionality.

## 9. Implementation update — v1.2 Smart Organization Update (M23)

The M23 series keeps this visual system and updates the component and screen contracts: Library has only Screenshots and Folders views with a compact toolbar and one Filter button; Library and Search share one tonal filter sheet (Category, Folder, Include subfolders, Imported date, Favorites only; Apply/Reset/Cancel); single-choice controls use tonal pills or tiles without checkmarks; Home orders search, import, Favorites, category shortcuts, recent screenshots and summary; Details groups Category, Folder and import date in one compact card before Personal note and Recognized text; Settings omits custom category and tag management. Custom tags and custom categories are retired and their names stay searchable as legacy metadata. Checkmarks remain only for real multi-selection or success feedback.
