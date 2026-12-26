# Rule-based classification

`KEYWORD_DICTIONARY.json` is the exact weight dictionary.
Normalize case and whitespace; match literal whole words/phrases
(Unicode-aware boundary where feasible), count each rule once, including
overlapping distinct rules. Score sum; winner only if score >= 4 and lead over
runner-up >= 2; ties, insufficient evidence, no text => Others. No statistical
confidence claims. Persist `category_source` automatic/manual; never overwrite
a manual category on OCR retry or classification. Unit tests must include mixed
chat/payment, repeated terms, boundaries (for example 'payment' not
'repayment'), no-text and ties. Do not expand the dictionary without evidence;
accuracy targets are not assumed. Meme classification is limited to text. Use
the fixture manifest for expected category from reference text, not a guarantee
of OCR output.

## Retained built-in categories (M21-A)

Only these eight built-in categories exist: Chats (1), Receipts (2),
Work & Study (3), Notes (4), Gaming (8), Shopping (9), Social Media (11), and
Others (6, last). The dictionary contains rules only for the retained
categories. Removed names (Inspiration, Memes, Food & Drinks, Places & Travel)
and former custom categories cannot be created again.

Schema v9 migration moves screenshots in removed built-in IDs 5, 7, 10 and 12
to Others with a manual source, deletes only those built-in rows, and
renumbers retained sort order. Fresh installs seed only the eight categories.

## Retired custom categories (M23-B, schema v11)

Custom category creation and management are removed. Settings has no Manage
categories entry and the Details category selector has only the eight
built-ins with Save category. Manual correction still saves
`category_source=manual` and automatic OCR never overwrites it; that contract
is unchanged.

Schema v11 migration:
- moves screenshots in custom categories to Others with `category_source =
  manual`;
- stores the former category name in `screenshots.legacy_category` and its
  normalized form in `search_legacy_category` for search (result label
  "Previous category");
- for each used custom category, creates or reuses a folder under the root
  folder **Migrated categories** and assigns only Unfiled screenshots to it;
  existing folder assignments, names, files and metadata are preserved;
- removes custom category rows and normalizes built-in sort order. No
  screenshot or image file is deleted.

Real SQLite regression tests (`test/m23b_test.dart`, `test/m21b_test.dart`,
`test/m22_test.dart`) cover v1→v12 category migration and legacy search.
