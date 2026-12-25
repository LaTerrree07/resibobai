# M24-A — Comprehensive UI/UX Audit

Date: 2026-12-25
Baseline: commit `85a4168` (`develop`), Signature UI v2, schema v12.
Method: source review of every screen, shared component, dialog, bottom
sheet and navigation flow, plus host-rendered previews with synthetic data
(no phone, no emulator). Previews are in
`07_Testing_and_QA/TEST_REPORTS/M24_PREVIEWS/before/`.

> Host-rendered previews are synthetic. They are not physical-device
> verification. Visual, TalkBack, keyboard and large-text checks on a real
> phone stay PENDING DEVICE QA.

## Reference principles used

| Reference | Principle taken |
|---|---|
| Files by Google | Practical hierarchy, clear folder rows, calm toolbar |
| Google Photos | Image-first grid, minimal overlay chrome, light selection |
| Linear | Restrained surfaces, strong type contrast, consistent icon sizes |
| Notion | Clean grouping of related metadata and actions |
| Material Design 3 | Accessible tonal states, 48 dp targets, predictable motion |

## What was inspected

Home, Library (Screenshots grid/list, Folders, Unfiled, breadcrumbs, batch
selection), Search (empty, recent, results, paging), Screenshot details,
full-image viewer, category selector sheet, folder picker sheet, shared filter
sheet, Settings, onboarding, import progress, confirmation dialogs, note and
rename dialogs, empty/loading/error states, snackbar feedback, navigation bar,
light and dark themes, phone widths 320–412 dp and 2x text.

## Findings

### Shared design system

| # | Severity | Finding |
|---|---|---|
| S1 | Medium | Motion ignores reduced-motion settings: `TonalChoiceTile`, `TonalSegmentedControl`, filter pills and onboarding dots use fixed 180–150 ms animations even when `MediaQuery.disableAnimations` is true. |
| S2 | Medium | Card styling is heavy and uniform: every list item, folder row, search result, metadata group and the toggle rows is a 1 dp bordered white card. This creates box-in-box nesting and weakens hierarchy. |
| S3 | Medium | Icon sizes drift between 16, 18, 20, 22 and 24 dp for the same roles (metadata, trailing actions, tile icons). |
| S4 | Low | Raw literals (`'Loading…'`, `'Load more'`, `'Close'`, `'Done'`, `'Importing screenshots…'` and others) sit beside `AppStrings`, so copy cannot be kept consistent. |
| S5 | Medium | Destructive confirm dialogs repeat inline `FilledButton.styleFrom(error…)` in three files; button order/label casing is not centralized. |
| S6 | Low | `AppBar` uses 20 sp `headlineSmall` while in-page titles use 28 sp `headlineLarge`, and several sheets use 20 sp headings without a consistent sheet header. |
| S7 | Low | Search field and toggle cards both use the strong control outline, so decorative containers compete with interactive controls. |

### Home

| # | Severity | Finding |
|---|---|---|
| H1 | High | Category shortcuts are outlined `ActionChip` pills. Together with the outlined Favorites button and outlined search field, the first screen reads as a row of pill buttons, not as a modern shortcut grid. |
| H2 | Medium | The "Categories" heading covers Favorites too, which is not a category. |
| H3 | Medium | The archive summary card packs four OCR states into one long text line, plus two conditional status rows, inside a heavy bordered card. |
| H4 | Low | The Favorites shortcut duplicates the outlined button style of secondary actions and does not read as a primary shortcut. |
| H5 | Low | Search is a read-only text field that looks editable. |

### Library

| # | Severity | Finding |
|---|---|---|
| L1 | High | Screenshot cards in the grid have different heights when titles wrap (1 vs 2 lines), so rows in the wrap layout do not align. |
| L2 | High | Grid card metadata is a category name plus a floating coloured OCR icon; the tile has no clear image-first hierarchy and the favourite star overlay is the only image affordance. |
| L3 | Medium | Toolbar uses three stacked rows plus a fourth count row: title/import, segmented control, count, then sort/grid/filter right-aligned. The result count sits alone on its own line while the icons float at the far right. |
| L4 | Medium | Filter state is only shown as an 8 dp badge dot; the active filter is not named in the toolbar. |
| L5 | Low | List view rows repeat the same bordered card as grid tiles and use an 80 dp thumbnail with trailing favorite button that squeezes long titles. |
| L6 | Low | Batch selection toolbar shows seven controls in a horizontal scroller with text and icon buttons mixed; ordering is workable but the destructive action is only colour-coded. |

### Folders

| # | Severity | Finding |
|---|---|---|
| F1 | High | Folder cards show two small summary lines (direct and recursive) that wrap awkwardly at phone width and make the card tall and noisy. |
| F2 | Medium | Breadcrumb "Folders" heading and the New folder button occupy two stacked rows above the list; the secondary button is full-width left aligned and competes with folder rows. |
| F3 | Low | Unfiled uses a chevron while folder rows use an overflow menu; the affordance is inconsistent. |
| F4 | Low | Folder icon tile and unfiled icon tile use different surfaces (primary container vs surface variant) without semantic reason. |

### Search

| # | Severity | Finding |
|---|---|---|
| Q1 | High | The Filter button sits alone on a right-aligned row under the search field, adding a mostly empty row and pushing results down. |
| Q2 | Medium | Result metadata is a row of same-styled strings (category, folder path, date, OCR icon) with space only and no separators, so values blur together ("Receipts Receipts 2026 2026-12-01"). |
| Q3 | Medium | The favourite state adds a separate "Favorite" line under the title instead of a compact inline indicator, adding height to every favourite result. |
| Q4 | Low | Pending-OCR note is placed above the result count and uses the same weight as the count. |

### Screenshot details

| # | Severity | Finding |
|---|---|---|
| D1 | High | The metadata card mixes three editable fields with dividers and three separate text buttons (Change category, Move to folder, Remove from folder), so actions are visually louder than the values. |
| D2 | Medium | "View full image" repeats the image tap affordance as a separate right-aligned text button; the image has no subtle badge/hint that it opens the viewer. |
| D3 | Medium | OCR status is a loose row between the metadata card and the next heading, with no visual grouping to the recognized text it describes. |
| D4 | Low | Note card uses a full-width outlined button under the note text; this is heavier than needed for an edit affordance. |
| D5 | Low | Share exists both in the app bar and in the bottom labeled actions. Both are retained for tested behavior, but the bottom action row needs clearer separation from the page end. |

### Supporting components

| # | Severity | Finding |
|---|---|---|
| C1 | Medium | Filter sheet uses filled unselected pills on the same surface tone as the sheet cards, creating a busy checkerboard of boxes; switches inside bordered cards add another box layer. |
| C2 | Medium | Bottom sheets have different header patterns: filter sheet has a title plus Reset text button with no close action; category selector and folder picker have a title with no close (folder picker has a close icon); search sheet has none. |
| C3 | Medium | Settings theme options sit inside a card with 4 dp padding, which makes the inner tonal selected row look like a card inside a card. |
| C4 | Low | Import progress and error states use raw English literals and a 88 dp gradient-less tile that differs from the 64 dp empty-state icon container. |
| C5 | Low | Image viewer app bar title style is defined inline; missing-image fallback is centered text only. |
| C6 | Low | Category selector sheet uses 2 dp vertical paddings between rows inside a card, while the filter sheet and Settings use 4 dp; selected-state spacing is not consistent. |

### Accessibility, layout, performance

| # | Severity | Finding |
|---|---|---|
| A1 | OK | Existing 48 dp targets, semantics labels for tonal controls, header semantics, 320 dp / 2x text coverage and contrast tokens pass host tests. These must stay. |
| A2 | Medium | At 2x text, grid tiles in a wrap layout with variable text heights amplify the alignment problem (L1). |
| A3 | OK | Thumbnails are bounded with `cacheWidth` (320 grid, 160 list, 144 search, 900 details) and `FilterQuality.low`. No change needed beyond keeping bounds. |
| P1 | Low | Home rebuilds the whole scroll column on every view-model change; acceptable for small counts, but splitting static sections into `const` widgets where possible reduces rebuild work. |

## Fix plan mapped to milestones

- **M24-B (Design System v3):** soft surface tokens (card elevation 0, subtle
  divider, lighter control outline only on inputs), reduced-motion-aware
  `AppMotion.resolve`, consistent icon sizes and radii, shared sheet header,
  shared destructive confirm dialog, unified raw strings, refined button and
  chip themes, icon-only filter affordance, tonal selected states kept.
- **M24-C (Core screens):** Home shortcut grid (icon + label + count tiles,
  Favorites as first shortcut), equal-height image-first screenshot cards
  with compact metadata, one-row Library toolbar with filter summary,
  compact folder rows with one combined count line and inline New folder
  action, Search filter inside the search row, clearer metadata separators,
  inline favourite indicator, Details metadata card restyle with
  grouped OCR section and compact image hint.
- **M24-D (Supporting components):** shared sheet header and cancel/close
  behaviour, calmer filter pill states, Settings spacing, onboarding/import/
  viewer/dialog/empty/loading/error consistency.
- **M24-E (Regression):** host tests for all themes, 320 dp, 2x text,
  semantics, filter behavior, no checkmarks on single-choice controls,
  non-regression of retained features; docs, previews and test report.

Schema changes: none.
