# M11 — QA and optimization

## Scope
Execute QA matrix; fix defects within scope, record before/after benchmarks; run host tests/analyze/debug build; physical integration and manual QA only when device available. Review privacy and accessibility, no P0/P1 unresolved for future release.

## Acceptance gate
Actual reports with pass/fail/blocked/not performed; no final release or signing. Stop after eligible work complete and list device tests for owner.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
