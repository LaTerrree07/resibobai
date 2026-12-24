# M09 — Local text retrieval

## Scope
Normalized literal instr matching on OCR/filename separately, bound SQL, category filters, 300 ms debounce, 30-record page, stable sort, stale-query guard, actual snippets and safe highlights.

## Acceptance gate
Unit/widget/DB tests for literal % _, case, numeric queries, rapid typing, pagination and retained state; 1k/5k benchmark device pending.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
