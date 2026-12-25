# M19-A — Opt-in local search history test report

Date: 2026-12-25
Previous verified checkpoint: M18 `29a52fe` on `origin/develop`.

## Database migration (v7 → v8)
- New table `recent_searches(id INTEGER PRIMARY KEY, query_key TEXT NOT NULL
  UNIQUE, display_query TEXT NOT NULL, last_used_at INTEGER NOT NULL)` and
  index on `last_used_at DESC`.
- Fresh schema inserts default setting `search_history_enabled = 'false'`.
- Upgrade from any earlier version creates the table and index and inserts
  the default setting only if it is missing (`ConflictAlgorithm.ignore`).
  Existing settings and screenshot data are untouched; no rows are deleted.

## Implementation
- Settings: `SettingsController.searchHistoryEnabled` (default false),
  loaded from `search_history_enabled`. Turning history off clears stored
  history before the preference is saved; turning it on saves `'true'`.
- Storage: `SearchHistoryRepository` (`recentSearches`, `recordSearch`,
  `removeRecentSearch`, `clearRecentSearches`). SQLite implementation in
  `ResiboDatabase` records in one transaction: delete the same normalized
  key, insert, then delete rows outside the newest 20 by
  `last_used_at DESC, id DESC`. Storage is local only; nothing is sent off
  the device.
- Search: `SearchViewModel.submitQuery` runs the search and records the
  trimmed query only on a completed interaction (keyboard Search action or
  tapping a recent entry). Typing alone never writes history.
  `SearchViewModel` reloads or clears visible recents when the setting
  changes. Errors in history storage never break searching.
- UI: Search idle state shows a Recent searches section when history is
  enabled and entries exist: each row is tappable to repeat the search, has a
  remove icon button (tooltip "Remove recent search"), and a Clear all
  action. With history off or empty, the existing guidance is unchanged.
  Settings has a new Search section with a Search history switch and an
  explanation that history stays on this device and is off by default.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" — 181 tests (10 new in `test/m19a_test.dart`) |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device checks | — | NOT PERFORMED / PENDING DEVICE QA |

### Coverage added (`test/m19a_test.dart`)
- History off by default; stored setting loads correctly.
- Enabling persists `true`; disabling persists `false` and clears entries.
- 20-entry cap, deduplication by normalized key, repeated query moves to the
  newest position.
- Typing does not record; submitted queries do; repeated searches dedupe;
  remove one; clear all.
- Disabled history records nothing; disabling clears visible recents.
- Search UI: recent section, tap to repeat, remove one, clear all; no section
  when disabled.
- Settings switch toggles and clears stored history when turned off.

## PENDING DEVICE QA
- Persistence of recent searches and setting across an app restart with the
  real SQLite database; TalkBack labels and 2x text layout of the recent list.

## Limitations
- Host tests use in-memory fakes for settings and recent searches; the SQLite
  v8 migration and dedupe transaction are verified on the device in final QA.
