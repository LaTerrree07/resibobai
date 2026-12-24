# M04 — SQLite and data models

## Scope
Implement exact schema, constraints, seed categories/settings, repository/service interfaces, migration safety, normalized filename derived column as documented, shared dependencies, persisted onboarding/theme/list/sort.

## Acceptance gate
DB integration tests on device (pending if absent), host unit/widget tests with fakes, Android build. No production in-memory DB or destructive migration.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
