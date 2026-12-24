# M08 — Weighted local rules

## Scope
Use JSON dictionary and exact scores/boundaries; Others fallback and manual source persisted; keep manual override on retries. Wire selector and repository updates.

## Acceptance gate
Unit tests for weights, tie, repeat, boundaries, manual override; actual OCR-linked categories pending device if unavailable.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
