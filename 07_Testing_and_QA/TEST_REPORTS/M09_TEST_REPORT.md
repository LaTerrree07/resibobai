# M09 — Content-based search test report

Date: 2026-12-25
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/app/search_view_model.dart`: normalized literal query, 300 ms
  debounce, generation token to discard stale async results, category filter
  including Others, persisted newest/oldest sort order, 30-record pages with
  `loadMore`, real result count, real pending-OCR count, error + retry,
  refresh on repository/settings changes, retained query while the tab stays
  alive.
- `lib/ui/search/search_screen.dart`: search field with clear action,
  category chips (All + six seeds including Others), real result count,
  pending-OCR note, empty-query guidance, loading, error/retry, no-results
  state, load-more paging, result cards with thumbnail, filename, actual OCR
  snippet or filename context, and OCR status icon + label.
- `lib/core/utils/search_snippet.dart`: builds snippets from the original OCR
  text or filename around the first literal match, with a
  normalized-to-original index mapping; highlights only true matches
  (`intelligenceContainer` cyan `#9EF1EF` with `onIntelligenceContainer`
  deep-space `#19182B` text); falls back to unhighlighted context when
  mapping is unreliable or the field has no match.
- Repository already performs bound SQLite `instr(search_text, ?)` and
  `instr(search_filename, ?)` separately on Dart-normalized values; SQLite
  matching has no wildcard behavior for `%` or `_`. Host tests use the fake
  repository with the same documented semantics; real SQLite execution is
  pending device verification.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" 92 tests, exit 0 |
| Debug build | `flutter build apk --debug` | Built `app-debug.apk`, exit 0 |

Tests cover: snippet literal match, whitespace/case/Unicode mapping,
`%` and `_` as literal characters, multiple highlights and truncation,
unhighlighted fallback; view-model literal `%`/`_`/case/numeric queries,
category filter including Others, stale-result discard with delayed
responses, 30-record paging and newest order, pending OCR count and retained
failed-OCR text search; UI debounce (no result before 300 ms), result count,
approved highlight colors, no-results, category filter, retained query and
results after returning from details and after tab switch, clear action,
pending note and load more.

## Physical-device checks — NOT PERFORMED

- Real SQLite `instr` search on device with real OCR text and filenames:
  NOT PERFORMED.
- 1,000 and 5,000 record search benchmarks on device: NOT PERFORMED.
- On-device keyboard, IME search action and scroll retention checks:
  NOT PERFORMED.
