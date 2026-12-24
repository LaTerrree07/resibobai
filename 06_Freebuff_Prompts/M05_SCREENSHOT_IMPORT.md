# M05 — Local import & storage

## Scope
Native image_picker multi-select photo picker; private original-quality validated PNG/JPEG copies; lost data handling; lifecycle state, temp rename, recovery, real counts, errors, duplicate independent.

## Acceptance gate
Test cancellation, copy failure, traversal, restart, recovery, original preservation; native picker/device tests manual. Build/host gates.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
