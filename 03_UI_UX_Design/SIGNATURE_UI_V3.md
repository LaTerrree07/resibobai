# Signature UI v3 — Design System Refinement (M24)

Signature UI v3 evolves Signature UI v2. Branding, the Manrope typeface, the
approved color tokens and Material 3 stay unchanged. v3 changes how surfaces,
spacing, states and motion are applied.

## Principles

1. Content first. Images, names and counts lead; chrome stays quiet.
2. Restrained surfaces. Fewer heavy borders. One card level for groups.
3. Clear hierarchy. Page title 28/700, section heading 20/700, item title
   16/600, body 14/400, metadata 12/500 (unchanged approved scale).
4. Tonal states. Single-choice controls use a soft `primaryContainer`
   background with emphasized type. No checkmark and no radio icon.
   Checkmarks stay only for multi-selection and success feedback.
5. Consistent icons. 16 dp inline metadata, 18 dp compact, 20 dp action
   icons, 24 dp standard icons.
6. Calm motion. Transitions are 150–250 ms and resolve to `Duration.zero`
   when the platform requests reduced motion.
7. Accessible by default. 48 dp minimum targets, semantic labels and selected
   state on every choice control, 320 dp and 2x text layouts.

## Tokens

- Spacing stays on the 4/8/12/16/20/24/32 scale. Screen padding is 16 dp
  below 360 dp width, 20 dp on standard phones and 24 dp at 600 dp and up.
- Radii: 8 dp small controls, 12 dp buttons and chips, 16 dp cards, inputs
  and thumbnails, 24 dp dialogs and bottom sheets.
- Sizes: touch target 48 dp, primary button 52 dp, search field 56 dp,
  folder tile 44 dp, list thumbnail 72 dp, search thumbnail 64 dp.
- Icon sizes in code use `AppSizes.iconSmall`, `iconCompact`, `iconAction`,
  `iconTrailing` and `icon`.

## Shared components

| Component | v3 behavior |
|---|---|
| `TonalSegmentedControl` | Soft `surfaceContainerHigh` track, `primaryContainer` selected pill, 48 dp segments, no checkmark. |
| `TonalChoiceTile` | Tonal selected row, 48 dp target, button/selected semantics. |
| `AppSheetHeader` | One sheet header: 20/700 title, optional Reset text action, optional close icon. Sheets use either a close icon or a bottom Cancel action, never both. |
| `AppPrimaryButton` | 52 dp filled button, loading state, 20 dp leading icon. |
| `AppSecondaryButton` | 48 dp outlined button with 20 dp leading icon. |
| `AppDangerButton` | Filled error-colored destructive action. |
| `showAppConfirmDialog` | Shared confirmation dialog with standard button order and optional destructive style. |
| `AppEmptyState` | 64 dp rounded tonal icon container, centered title, optional body and action. |

## Theme refinements

- Cards: white (dark: `darkSurface`) on the page background, 16 dp radius,
  no elevation, subtle divider border at 75% opacity.
- Chips: no checkmark, pill shape kept from the approved v2 contract.
- Inputs: filled, 16 dp radius, 56 dp search height, control outline kept
  for contrast.
- Navigation bar: 68 dp height, rounded selected indicator, selected label
  weight 700.
- Dialogs: 24 dp radius, 20 dp title style, consistent inset padding.
- Bottom sheets: 24 dp top radius, 36 x 4 drag handle.
- Menus: 16 dp radius, elevation 3.
- Snackbars: floating, 12 dp radius, 16 dp horizontal inset.

## Not changed

- Color tokens in `02_Branding_and_Assets/color-tokens.json`.
- Manrope as the only app typeface.
- The three themes (Light, Dark, System).
- Offline architecture, data schema and feature set.
