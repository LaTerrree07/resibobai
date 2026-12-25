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
can be created again only as custom categories.

Schema v9 migration moves screenshots in removed built-in IDs 5, 7, 10 and 12
to Others with a manual source, deletes only those built-in rows, and
renumbers retained sort order. Screenshot metadata and custom categories are
preserved. Fresh installs seed only the eight categories.

Custom category management (Settings → Manage categories) is still present in
M21. Deleting a custom category moves its screenshots to Others with a manual
source and keeps all other metadata. M22 regression tests cover the category
migration on real SQLite (v1→v10).
