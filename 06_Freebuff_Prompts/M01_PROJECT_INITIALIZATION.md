# M01 — Android project foundation

## Scope
Initialize safe develop repo as documented; create Flutter Android-only project at 10_Application_Source/resibobai. Provisional com.resibobai.app, version 0.1.0+1. Preserve current Flutter; resolve compatible JDK/Gradle/AGP without global changes. Remove template counter demo, use minimal real shell.

## Acceptance gate
flutter analyze, flutter test, flutter build apk --debug pass; phone run if available. No release signing. If no phone mark provisional and continue independent tasks.

Follow AGENTS.md, PROJECT_REQUIREMENTS.md, relevant specifications and Git workflow. Only authorized changes. Run applicable host tests and Android debug build; mark physical device checks NOT PERFORMED when unavailable. Commit and push coherent verified changes only on develop after diff/secret review; no main merge. Record actual outputs, files, versions, hash/push status, pending checks and blockers. Continue next eligible milestone under master prompt, otherwise stop.
