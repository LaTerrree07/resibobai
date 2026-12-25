# M17 — Multi-select and safe batch actions test report

Date: 2026-12-25
Previous verified checkpoint: M16-B `75ecc67` on `origin/develop`.

## Changes
- No schema change: schema stays at v6.
- Repository batch methods (one transaction each, ready rows only, return
  updated count): `setFavoriteMany(ids, favorite, updatedAt)` and
  `updateCategoryMany(ids, categoryId, updatedAt)` with `manual` category
  source. Parameterized `IN` placeholders; no string concatenation of IDs.
- `SharePort.shareFiles` added (single native share call with multiple files).
- New `BatchActionsService`: category/favorite batch updates, share preflight
  (max 10 images, every selected archive file must exist before the share
  sheet opens; otherwise nothing is shared and missing IDs are returned),
  and serial deletion through the existing single-item deletion lifecycle with
  per-item success/failure counts.
- `LibraryViewModel` selection state: long press enters selection mode, tap
  toggles, 50-item limit, select all loaded (visible items only), clear,
  exit, keep failed IDs after partial batch operations, selection clears on
  filter or sort change with a notice.
- Library contextual action bar: exit (close) button, actual selected count,
  Select all loaded, Clear selection (actions disabled at zero), change
  category, add/remove favorites, share, delete. Android back exits selection
  mode through `PopScope`.
- Grid and list tiles show selection checkmarks and selected border; long
  press enters selection; tap toggles while selecting.
- Batch delete requires confirmation showing the exact count and explains that
  gallery originals are not changed. Partial failures keep only still-ready
  failed IDs selected and report success/failure counts. Share above 10 shows
  the limit message and does not share. Operations are serialized with a busy
  flag.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" (6 new in `test/m17_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA (host-first authorization) |

New tests cover: selection limit 50, select all loaded, clear/exit, filter
reset notice, batch category/favorite update only ready rows, share cap and
missing-file preflight with no partial share, explicit multi-file share call,
partial deletion failure counts, Library long-press flow, zero-selection
disabled actions, back exit, delete confirmation count and completion.

## PENDING DEVICE QA
- Real multi-image Android share sheet and archive-only deletion on the phone
  with synthetic copies; TalkBack labels and 2x text layout of the contextual
  action bar; process interruption during batch delete.

## Limitations
Host tests use the in-memory repository fake and mocked native share. Native
share sheet and real file deletion are verified only in device QA.
