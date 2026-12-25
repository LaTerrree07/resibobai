# M08 — Smart categorization test report

Date: 2026-12-25
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- Copied the approved `04_Architecture_and_Database/KEYWORD_DICTIONARY.json`
  unchanged to `assets/keywords/KEYWORD_DICTIONARY.json` and bundled it as an
  app asset.
- `lib/data/services/categorizer.dart`: `CategoryRuleSet.fromJsonString`
  parses thresholds (`minimum_score` 4, `minimum_lead` 2), fallback category
  (`Others`) and all weights. Classification normalizes text (lowercase,
  whitespace collapse, trim), matches each rule once as a literal whole
  word/phrase with Unicode-aware letter/number boundaries
  (`(?<![\p{L}\p{N}])...`), sums weights, and selects the winner only when
  score >= 4 and lead over the runner-up >= 2. Ties, low lead, low score,
  empty text and no text fall back to Others.
- OCR completion (`OcrQueue` + repository `completeOcr`) stores the automatic
  category only when `category_source = 'automatic'`; manual categories are
  never overwritten by OCR retry or classification.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" exit 0 |
| Debug build | `flutter build apk --debug` | Built `app-debug.apk`, exit 0 |

Unit tests (`test/categorizer_test.dart`) cover: bundled asset equals the
approved source file; thresholds; exact weight sums (receipt = 16); whole
word/phrase boundaries (`repayment` does not match `payment`, `to-do` vs
`todo`, Unicode boundaries, punctuation); repeated terms counted once; mixed
chat/payment tie; ties and insufficient lead; minimum score and lead
requirements; empty/no text; manual category preserved on retry; and every
manifest reference text classifying as its `expected_rule_category`
(60 fixtures). These use reference labels, not real OCR output.

## Physical-device checks — NOT PERFORMED

- Actual OCR output feeding automatic categories on device: NOT PERFORMED.
- Review of real screenshot category results and manual corrections on
  device: NOT PERFORMED.
