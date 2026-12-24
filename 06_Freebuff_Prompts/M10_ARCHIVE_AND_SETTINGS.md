# M10 — Management and privacy

## Scope
Explicit copy/share, single-item delete confirmation + recovery, storage usage and settings/about/licenses; exclude sensitive backups, inspect permissions; no bulk delete.

## Acceptance gate
Test original preservation, deletion interruption, sharing manual, cache/storage behavior, settings persistence; inspect backup and permissions. No public privacy claims.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
