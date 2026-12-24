# ResiboBai — Brand Guidelines v1.1

**Direction:** Concept C — Resibo Intelligence / C1 Smart Scan  
**Date:** 25 December 2026  
**Status:** User-approved creative direction; approved design baseline; English copy update for Phase 3. Android integration, wordmark outline export and originality clearance remain pending.  
**Budget:** ₱0. No app implementation in this phase.

## 1. Brand foundation

- Name: **ResiboBai** (always preserve capitalization).
- Official tagline: **Naay resibo, walay lusot.**
- Category: Intelligent, offline-first screenshot organizer; not just a receipt scanner or expense tracker.
- Mission: Make saved digital information easy to organize, search, and retrieve while respecting user privacy.
- Promise: Less scrolling. More finding.
- Personality: Clever, reliable, approachable, witty; futuristic minimalism, not gamer RGB or generic chatbot styling.
- Philosophy: Premium by design. Intelligent by function. Bisaya by name.
- Android-first; local storage and on-device OCR; no new functional requirements or architecture changes are authorized by branding.

## 2. Logo and wordmark

C1 Smart Scan combines a four-corner scan frame, three left-aligned recognition lines and a cyan intelligence dot at the upper-right corner. The mark uses a 108-unit artboard, rounded 5.5-unit strokes, and a 6-unit dot radius. The standalone tile is 100 units square with a 25-unit corner radius. Use the included SVGs rather than redrawing them.

Primary tile: #7964ED, white mark, #9EF1EF dot. Light and dark presentations use the same tile. Monochrome variants replace the dot with the same color as the mark. The transparent light symbol uses white and cyan on sufficiently dark surfaces; the transparent dark symbol uses deep violet throughout for contrast on pale surfaces. Never use the cyan dot alone as an interactive indicator. Maintain clear space of 25% of the symbol width around brand lockups. No gradient, glow, distortions, shadows or tagline inside the launcher icon.

Wordmark specification: Manrope 800, exact casing ResiboBai, with Resibo in #19182B on light / #FFFFFF on dark and Bai in #5943CC on light / #AB9DFF on dark. Use single-color versions for monochrome. Horizontal lockup: tile left, wordmark right, gap about 25% of tile width; stacked lockup: centered tile over wordmark. Optional tagline in Manrope 400, visually secondary. Final outlined wordmark SVG is not included; use the official locally bundled Manrope for the in-app wordmark; outlined export is deferred until needed. Do not substitute a different font silently.

Minimum size recommendation: tile at least 24 dp for non-launcher brand use; review at actual device scale. No small tagline below the wordmark if unreadable. Do not claim trademark clearance; perform name/logo similarity checks before public release.

## 3. Color system

`color-tokens.json` is the design reference. Brand violet #7964ED is for the logo and decorative branding; use deep violet #5943CC for light mode functional buttons and lavender #AB9DFF for dark mode. Use cyan as a restrained intelligence accent on a dark surface or a cyan container with deep-space foreground. Never use pale cyan as normal text or essential controls on white. Dividers are decorative; use the control outline for essential boundaries. Use semantic success/warning/error colors with icon and/or text; never communicate status using color alone. Selected/pressed/disabled states will be completed and tested in Phase 3.

| Role | Light | Dark |
|---|---|---|
| Background | #F8F7FC | #12111E |
| Surface | #FFFFFF | #201F31 |
| Surface variant | #F0EDF7 | #29273C |
| Primary | #5943CC | #AB9DFF |
| On primary | #FFFFFF | #19182B |
| Primary container | #EAE5FF | #30294F |
| On primary container | #242239 | #F0EDF9 |
| Primary text | #242239 | #F0EDF9 |
| Secondary text | #625F76 | #B8B5CC |
| Divider | #DDD9E9 | #37354A |
| Control outline | #827D99 | #77748B |
| Intelligence container | #9EF1EF | #9EF1EF |
| On intelligence container | #19182B | #19182B |
| Success | #267348 | #85D5A1 |
| Warning | #8A590A | #F4C66B |
| Error | #B3261E | #FFB4AB |
| Information | #245F9E | #9CCBFF |

Calculated WCAG sRGB contrast (rounded): light primary button 6.78:1; dark primary button 7.46:1; light text/background 14.46:1; light secondary/background 5.76:1; dark text/background 16.17:1; dark secondary/background 9.35:1; dark text on cyan 13.49:1. White on signature violet is 4.32:1, below 4.5:1 for normal text, hence not an ordinary button background. Control outline against light/dark surface is 3.93:1 / 3.58:1. These are selected numerical checks, not a certification or full app accessibility test.

## 4. Typography and layout

Manrope, locally bundled at implementation time with SIL OFL 1.1 license; no runtime font fetching. Use a single family with Android system fallback for missing glyphs. Verify tagline glyphs, punctuation, ₱, large text and long labels. Font binaries are not bundled in this kit.

| Style | Size (sp) | Weight | Line height (sp) |
|---|---:|---:|---:|
| Onboarding display | 32 | 800 | 40 |
| Screen heading | 28 | 700 | 36 |
| Section heading | 22 | 700 | 28 |
| Card title | 16 | 600 | 24 |
| Body large | 16 | 400 | 24 |
| Body | 14 | 400 | 22 |
| Button | 14 | 600 | 20 |
| Label | 12 | 500 | 18 |
| Metadata | 12 | 400 | 18 |

Material 3; 4 dp spacing grid; screen padding 16–24 dp; card padding 16 dp and spacing 12 dp; radius 8/12/16/24 dp; buttons 48–52 dp; minimum interactive targets 48×48 dp; icon size 24 dp; subtle 1 dp borders; flat/tonal elevation; lightweight 150–250 ms motion where useful and respect reduced animation preferences. Use built-in Material Rounded icons; do not mix unrelated icon families. Prefer recognizable labels for navigation, accessible icon button descriptions and obvious keyboard/focus states. Support light, dark and system themes. Avoid using gradients, glassmorphism, large decorative dashboards or unnecessary animations. Screenshots remain the visual focus.

## 5. Android icon and splash

- `android/icon-master.svg`, 1024 and 512 px opaque square PNGs: master/store artwork (store publication not required for MVP).
- `adaptive-foreground.svg`, `adaptive-background.svg`, `adaptive-monochrome.svg`: separate 108×108 design layers with corresponding 432×432 PNG exports. Background is full-bleed violet. Foreground/monochrome transparent with no pre-baked mask. Foreground mark is scaled to 75% around center for Android safe zone. Measured nontransparent pixels above 50% alpha are within a 32.0 dp radius, inside the 33 dp safe radius.
- `previews/`: representative circular and rounded-square masks plus 24 and 48 px thumbnails. These are simulated crops, not screenshots of Android launchers.
- During implementation, generate Android density-specific and legacy icons as appropriate; test launcher masks and Android themed icons on target physical Android devices only. No Android XML, Flutter code or project configuration in this kit.
- Splash: native Android system splash, light #F8F7FC / dark #19182B, centered primary icon, no artificial delay, no mandatory custom second splash. Verify actual platform icon scaling and masking separately.

## 6. Onboarding and voice

English throughout the UI, onboarding, notifications, errors, marketing and documentation. The only Bisaya branding exceptions are the name ResiboBai and its official tagline, “Naay resibo, walay lusot.” Do not translate or alter user-imported content. The voice is clear, friendly, clever and professional. This section supersedes all earlier Bisaya microcopy proposals.

| Context | Copy |
|---|---|
| Home headline | Find what matters. |
| Home subtitle | Your screenshots, organized and searchable. |
| Search | Search your screenshots |
| Empty library | Your library is empty. |
| No results | No matching screenshots found. |
| Import success | Screenshots imported successfully. |
| OCR in progress | Recognizing text… |
| OCR complete | Text recognized. |
| No readable text | No readable text detected. |
| Copy success | Text copied. |
| Recoverable error | Something went wrong. |
| Offline (when relevant) | Available offline. |
| Marketing | Less scrolling. More finding. |

For errors, add a clear explanation and next action. For destructive actions, state what is deleted, recoverability and whether gallery originals are affected. Privacy content must reflect verified implementation, including Android backup behavior.

Three skippable first-launch onboarding screens:
1. **A home for your screenshots.** Organize your screenshots without endless gallery scrolling. Illustration: stacked screenshot frames.
2. **Find it in seconds.** Search for words inside screenshots using on-device text recognition. Illustration: scan frame and cyan highlight. This is a design headline, not a measured speed guarantee; change to “Find what matters” if necessary before release.
3. **Your data stays yours.** Core features are designed to use local storage and on-device recognition without an account or cloud upload. Illustration: local device and privacy motif. Verify actual backup and network behavior before publishing.

Primary actions: Next, Get started; visible Skip. No upfront permissions without a relevant action. No new feature scope implied.

## 7. Freebuff handoff and QA

Use this guide and color-tokens.json as the visual baseline, with the supplied SVG source. Implementation only after the owner sends MASTER_EXECUTION_PROMPT.md. Use ../03_UI_UX_Design/UI_UX_SPECIFICATION.md for the Phase 3 design baseline. Engineering details and actual accessibility verification remain pending. No paid assets, trials, dependencies or external services introduced by the brand system. Do not replace approved colors, icon geometry, typography, local data strategy or architectural choices without discussing with the owner.

Before release: export final Manrope wordmark outlines; check logo/name similarity; confirm font/license in repository; inspect Android launcher masks and themed icons on devices; test full component contrast, large text, focus and touch targets; validate all privacy and deletion statements; review both themes. Branding is a visual baseline, not proof of implemented functionality.

## References

- Android adaptive icons: https://developer.android.com/develop/ui/compose/system/icon_design_adaptive
- Android splash: https://developer.android.com/develop/ui/views/launch/splash-screen/
- Android icon tooling: https://developer.android.com/studio/write/create-app-icons
- Manrope official Google Fonts license: https://github.com/google/fonts/blob/main/ofl/manrope/OFL.txt
- Manrope font specimen: https://fonts.google.com/specimen/Manrope
- W3C text contrast: https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum
- W3C non-text contrast: https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast
