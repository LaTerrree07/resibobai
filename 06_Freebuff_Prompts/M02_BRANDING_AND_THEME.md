# M02 — Visual foundation

## Scope
Use actual C1 assets/color-tokens and Manrope from official source with OFL, local bundled font (no runtime downloads). Material 3, rounded icons, light/dark/system. Configure adaptive/legacy icon and native splash with supplied layers, no artificial delay.

## Acceptance gate
Theme/widget tests, contrast and semantics; actual launcher/splash on phone pending if unavailable. M04 persists theme; do not pretend persistence before M04.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
