# M03 — Application shell and onboarding test report

Date: 2026-12-24
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/app/app.dart`: root app listens to `SettingsController` (theme mode +
  onboarding completion). First launch shows onboarding; completed shows
  `AppShell`.
- `lib/ui/onboarding/onboarding_screen.dart`: three skippable pages using the
  approved English headlines/bodies, page indicators with semantics, visible
  Skip, Next/Get started. Skip and Get started persist onboarding completion
  through the settings controller (SQLite persistence lands in M04).
- `lib/app/app_shell.dart`: Home/Library/Search tabs in an `IndexedStack`
  (tab state preserved), labelled `NavigationBar` with home/library/search
  icons, Settings pushed from Home.
- `lib/ui/home/home_screen.dart`, `library_screen.dart`, `search_screen.dart`:
  real empty states and shared `AppSearchField`; unavailable Import action is
  disabled until M05. Search entry on Home switches to Search tab.
- `lib/ui/settings/settings_screen.dart`: Light/Dark/System theme choice
  persisted via `SettingsController` (session store in M03; SQLite in M04).
- Shared components (`app_widgets.dart`, `app_search_field.dart`,
  `resibobai_wordmark.dart`), models/enums and `SettingsController`.
- `main.dart` configures the Android system Photo Picker through
  `ImagePickerAndroid.useAndroidPhotoPicker = true`. Added
  `image_picker_platform_interface` (already a transitive dependency of the
  approved `image_picker`/`image_picker_android`) to access the registered
  platform instance directly.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Dependencies | `flutter pub get` | exit 0 |
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" 26 tests, exit 0. Covers onboarding (Next/Get started/Skip/page semantics), tabs and IndexedStack preservation, Home search entry opens Search, Settings open/back, large text scale (2.0) on onboarding/shell, disabled import action, settings defaults/persistence/invalid values, theme rendering and wordmark. |
| Debug build | `flutter build apk --debug` | `√ Built build\app\outputs\flutter-apk\app-debug.apk` exit 0 |

## Physical-device checks — NOT PERFORMED

- Onboarding touch/scroll and system Back behavior on device: NOT PERFORMED.
- Device screen reader/real large-font checks: NOT PERFORMED.

## Notes

- M03 uses a temporary session-only settings store (`SessionSettingsStore`);
  it is not a database and does not persist across restarts. M04 replaces it
  with SQLite-backed settings persistence.
- Host tests use fakes for settings storage.
