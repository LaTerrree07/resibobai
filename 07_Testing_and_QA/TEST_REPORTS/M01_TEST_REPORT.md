# Test report — M01 Android project foundation

- Milestone: M01
- Date: 2026-12-24
- Device: none connected (physical phone not detected; no emulator used)
- App version: 0.1.0+1 (com.resibobai.app)
- Toolchain: Flutter 3.47.7 stable, Dart 3.13.5, Java (Android Studio JBR) 25.0.3, Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0, compileSdk/targetSdk 36, minSdk 24
- Commit: see DEVELOPMENT_PROGRESS.md M01 entry

| ID | Check | Command | Expected | Actual | Status |
|---|---|---|---|---|---|
| M01-H1 | Pub get | `flutter pub get` | Exit 0, lockfile written | Exit 0, 26 deps resolved | Passed (host) |
| M01-H2 | Static analysis | `flutter analyze` | No issues | "No issues found!" exit 0 | Passed (host) |
| M01-H3 | Widget smoke test | `flutter test` | Pass | 1 test passed, exit 0 | Passed (host) |
| M01-H4 | Android debug build | `flutter build apk --debug` | APK built | `build\app\outputs\flutter-apk\app-debug.apk` built, exit 0 | Passed (host) |
| M01-D1 | Install and launch on physical phone | `flutter run -d <device>` | App opens | No device connected | Not Performed |
| M01-D2 | Launch label/icon on device | manual | "ResiboBai" label | No device connected | Not Performed |

Notes:
- Debug build is debug-signed only; no release signing, no APK committed or distributed.
- `flutter_lints ^6.0.0` is a dev dependency from the official Flutter template; no runtime dependencies added in M01.
- Physical-device results are pending owner verification; M01 is provisional and not fully verified.
