# M15-A — Screenshot favorites test report

Date: 2026-12-25
Previous verified checkpoint: M14-B `2cdcf36` on `origin/develop`.

## Changes
- Schema version 4 (additive): `screenshots.is_favorite INTEGER NOT NULL
  DEFAULT 0 CHECK (is_favorite IN (0, 1))`. v3→v4 uses a single `ALTER TABLE
  ADD COLUMN`; existing rows default to not favorite. `onCreate` produces the
  same column. No data is removed or rewritten.
- `Screenshot.isFavorite` (default `false`), `copyWith` support and repository
  `setFavorite(id, favorite, updatedAt)`. Setting a repeated value is
  idempotent; only ready records are updated.
- `readyScreenshots`, `countReady`, `searchReady` and `countSearchReady` accept
  `favoritesOnly` and combine it with category and query filters with AND.
  Favorite counts come from real rows.
- Details: star toggle next to the name with tooltips "Add to favorites" /
  "Remove from favorites"; feedback snackbar only after success; error message
  keeps the previous state.
- Home: Favorites shortcut with real count; opens Library filtered to
  favorites.
- Library: Favorites filter chip, favorite badge on grid cards, favorite
  toggle on list rows, empty state for no favorites.
- Search: Favorites filter chip combined with query and category; favorite
  filter alone browses favorite results without a query.
- Cards and search results show a subtle star indicator (with a semantic
  label) on favorite items.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" 138 tests (130 + 8 new in `test/m15a_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA (host-first authorization) |

New tests cover: default false, favorite/unfavorite and idempotent repeated
set, filters combined with category and query, real counts, OCR completion and
manual category change preserving the flag, deletion removing the record,
Library and Search view models, Search filter-only browsing, Details star
toggle with success feedback, Home shortcut count and Library filter chip.

## PENDING DEVICE QA
- Real v3→v4 SQLite migration on the phone and favorite persistence across
  app restart.
- Star toggle semantics with TalkBack, 2x text layout of the chip row and
  card badge, and visual review of the star indicator in light/dark themes.

## Limitations
Host tests use the in-memory repository fake. Real SQLite migration and
persistence are verified only when run on a device during M20 device QA.
