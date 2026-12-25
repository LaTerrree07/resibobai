# M14-B — Expanded built-in categories test report

Date: 2026-12-25
Previous verified checkpoint: M14-A `ad281d6` on `origin/develop`.

## Changes
- Built-in categories kept: Chats (1), Receipts (2), Work & Study (3), Notes (4),
  Memes (5), Others (6). Added Places & Travel (7), Gaming (8), Shopping (9),
  Food & Drinks (10), Social Media (11), Inspiration (12). Others keeps ID 6
  as the automatic fallback and is displayed last.
- Schema version 3 (additive): `categories.name_key TEXT NOT NULL` with a
  unique index, and `categories.is_builtin INTEGER NOT NULL DEFAULT 1` with a
  0/1 check. v2→v3 migration backfills normalized keys, fails closed on
  duplicate names or ID/name collisions, and inserts the six new built-ins by
  stable ID. `onCreate` produces the same schema and seeds. Existing
  screenshot categories and manual choices are unchanged; no automatic
  reclassification.
- Keyword dictionary extended with the six approved rule sets in both
  `04_Architecture_and_Database/KEYWORD_DICTIONARY.json` and the bundled asset.
  Existing rules and thresholds (score ≥ 4, lead ≥ 2, tie/weak → Others) are
  unchanged.
- Home shows six category shortcuts plus "View all categories", which opens a
  sheet listing all categories with real counts and opens Library filtered by
  the chosen category. Library/Search filters and the category picker load all
  categories from the database; new Material Rounded icons added for the new
  categories.

## Checks (working dir `10_Application_Source/resibobai`)
| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | "No issues found!" |
| Host tests | `flutter test` | "All tests passed!" 130 tests (126 + 4 new in `test/m14b_test.dart`); all 60 existing fixture references still classify as before |
| Debug build | `flutter build apk --debug` | exit 0 |
| Device install/migration | `adb install -r` on `22101320G` Android 14; app opened on Home | Success; real v2→v3 migration completed, Home showed the original 5 records with all text recognized, no FATAL/Flutter/SQLite errors in logcat |

New tests cover: stable IDs/order/Others last, clear examples for each new
category, payment-vs-shopping, chat-about-game and travel-conversation
ambiguity → Others, empty/no-text → Others, and Home six shortcuts plus the
View all categories sheet.

## Device checks NOT PERFORMED
On-device category picker/filter display, importing synthetic text for each
new category and screen reader labels were not exercised on the phone
(host-tested only). No automatic reclassification of existing records.

## Limitations
Starter weights are deterministic rules, not measured accuracy.
Text-free scenery/game images remain manual/Others.
