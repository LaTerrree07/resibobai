# M02 — Branding and theme test report

Date: 2026-12-24
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Asset status

Recovered approved assets confirmed present in `02_Branding_and_Assets/`:
`color-tokens.json`, `logos/` (SVG + PNG exports), `android/` (icon-master,
adaptive foreground/background/monochrome SVG + 432/512/1024 PNG exports),
`previews/`. No logo was redrawn.

Manrope font fetched at implementation time from the official Google Fonts
repository:
- `assets/fonts/Manrope-Variable.ttf` — `https://raw.githubusercontent.com/google/fonts/main/ofl/manrope/Manrope%5Bwght%5D.ttf`
- `assets/licenses/Manrope-OFL.txt` — `https://raw.githubusercontent.com/google/fonts/main/ofl/manrope/OFL.txt` (SIL OFL 1.1; header verified: "Copyright 2018 The Manrope Project Authors").

## Implemented

- `lib/core/constants/app_colors.dart`: approved light/dark tokens from
  `color-tokens.json`, Material `ColorScheme` builders, `AppBrandColors`
  theme extension with semantic colors.
- `lib/core/constants/app_strings.dart`: approved English copy.
- `lib/core/theme/app_dimens.dart`, `app_typography.dart`, `app_theme.dart`:
  spacing (4 dp grid, 16/24 margins, 16 card padding, 12 gap), radii 8/12/16/24,
  buttons 48–52 dp, 24 dp icons, Manrope styles with exact sizes/weights/line
  heights using `FontVariation('wght', ...)`, Material 3 component themes,
  Light/Dark/System theme mode.
- Reusable widgets: `ResiboBaiWordmark` (approved C1 PNG export + Manrope
  wordmark colors), `AppPrimaryButton`, `AppSecondaryButton`,
  `AppSectionHeading`, `AppEmptyState`, `AppPagePadding`.
- Android: adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml`) with supplied
  foreground/background/monochrome layers at all densities, legacy launcher
  icons resized from `icon-master-512.png`, native splash background
  `#F8F7FC` light / `#19182B` dark with centered primary icon (pre-Android 12
  layer-list and Android 12+ `values-v31` splash attributes), no artificial
  delay. Backup excluded via `android:allowBackup="false"` plus
  `backup_rules.xml` and `data_extraction_rules.xml`.
- Theme mode is in-session only in M02; persistence is added in M04 as required.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Dependencies | `flutter pub get` | Exit 0. Added approved packages: sqflite 2.4.8, image_picker 1.2.4, image_picker_android 0.8.13+26, path_provider 2.1.7, path 1.9.1, google_mlkit_text_recognition 1.0.3, share_plus 13.3.1. |
| Analyze | `flutter analyze` | "No issues found!" exit 0. |
| Widget/unit tests | `flutter test` | "All tests passed!" 14 tests, exit 0. Covers token values against `color-tokens.json`, contrast ratios, typography, spacing/radii, themes, theme mode rendering, wordmark colors/semantics, 48 dp touch targets, busy-button guard, large text scaling, header semantics. |
| Debug build | `flutter build apk --debug` | `√ Built build\app\outputs\flutter-apk\app-debug.apk` exit 0. First build failed on `android:postSplashScreenTheme` (not an Android framework attribute); line removed and rebuild passed. |

## Physical-device checks — NOT PERFORMED

- Launcher icon masks (circle, rounded square, squircle), monochrome/themed icon, adaptive safe zone: NOT PERFORMED (no physical device detected).
- Light/dark native splash and Android 12+ splash scaling: NOT PERFORMED.
- Device contrast/accessibility review at real scale: NOT PERFORMED.

## Pending / notes

- Font glyph coverage for tagline and `₱` is bundled via Manrope; device
  rendering check pending.
- Final outlined wordmark export remains deferred per BRAND_GUIDELINES.md §2/§7.
- Device tests are provisional; M02 is not device-verified.
