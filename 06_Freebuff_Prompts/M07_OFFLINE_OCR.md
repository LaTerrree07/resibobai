# M07 — Bundled Latin OCR

## Scope
Integrate approved ML Kit dependency; verify bundled Android model; sequential persisted queue, statuses, retry, recovery, previous text preservation and sanitized errors. No background worker.

## Acceptance gate
Fake-service host state tests plus actual fresh-install airplane mode test on physical phone (required for full verification). Debug build, inspect bundled dependency. Never fabricate OCR.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
