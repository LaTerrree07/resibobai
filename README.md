<p align="center">
  <img src="assets/brand/smart-scan-primary.png" alt="ResiboBai logo" width="128" />
</p>

<h1 align="center">ResiboBai</h1>

<p align="center">
  <strong>Naay resibo, walay lusot.</strong>
</p>

<p align="center">
  Offline-first screenshot organizer for Android. Import screenshots, run on-device OCR,
  categorize them, and search them locally. No account and no cloud upload.
</p>

<p align="center">
  <a href="#overview">Overview</a> ·
  <a href="#features">Features</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#setup">Setup</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#known-limitations">Known limitations</a>
</p>

## Technology

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com)
[![SQLite](https://img.shields.io/badge/SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white)](https://www.sqlite.org)
[![Google ML Kit](https://img.shields.io/badge/Google%20ML%20Kit-4285F4?style=for-the-badge&logo=google&logoColor=white)](https://developers.google.com/ml-kit)
[![Material Design 3](https://img.shields.io/badge/Material%20Design%203-757575?style=for-the-badge&logo=materialdesign&logoColor=white)](https://m3.material.io)

## Development tools

[![Visual Studio Code](https://img.shields.io/badge/Visual%20Studio%20Code-007ACC?style=for-the-badge&logo=visualstudiocode&logoColor=white)](https://code.visualstudio.com)
[![Git](https://img.shields.io/badge/Git-F05032?style=for-the-badge&logo=git&logoColor=white)](https://git-scm.com)
[![GitHub](https://img.shields.io/badge/GitHub-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com)

## Screenshots

<p align="center">
  <img src="docs/screenshots/home.png" alt="Home screen" width="24%" />
  <img src="docs/screenshots/library.png" alt="Library screen" width="24%" />
  <img src="docs/screenshots/search.png" alt="Search screen" width="24%" />
  <img src="docs/screenshots/details.png" alt="Details screen" width="24%" />
</p>

## Installation (Android)

For ordinary users. No account, internet connection for core features, or computer is required.

Minimum supported Android version: Android 7.0 (API 24) or later.

1. Visit the GitHub Releases page.
2. Download the appropriate ResiboBai APK using your Android phone.
3. Open the downloaded APK from your Downloads folder.
4. If prompted, allow installation from the browser or file manager you are using.
5. Tap Install.
6. Open ResiboBai and start importing screenshots.

No signed release APK is published yet. The public download is not available at this time.

<p align="center">
  <a href="https://github.com/LaTerrree07/resibobai/releases">
    <img src="https://img.shields.io/badge/Download-APK-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download APK" />
  </a>
</p>

When a release is available, the APK download will be on the
[GitHub Releases page](https://github.com/LaTerrree07/resibobai/releases).

To update: install the newer APK over the existing app. Do not uninstall first.
Uninstalling first may remove your local data.

## Overview

ResiboBai is an Android app for organizing screenshots. It imports images through the
system photo picker, runs OCR on the device with Google ML Kit, categorizes them with a
bundled keyword dictionary, and stores everything in a local SQLite database. Search runs
across OCR text, filenames, categories, folders, notes, and legacy metadata.

## Features

- Import screenshots through the Android system photo picker.
- On-device OCR with Google ML Kit. No network required.
- Automatic categorization using a bundled keyword dictionary.
- Full-text search across OCR text, filenames, categories, folders, notes, and legacy metadata.
- Nested folders, favorites, and personal notes.
- Category, folder, and date filters.
- Batch select, move, favorite, and delete.
- Exact duplicate detection.
- Light, dark, and system themes.
- Manrope typography.

## Architecture

The app uses a simplified MVVM structure with ChangeNotifier and repositories.

- UI screens and widgets live in `lib/ui`.
- View models and controllers live in `lib/app`.
- Repositories and services live in `lib/data`.
- Core constants, theme, and utilities live in `lib/core`.
- SQLite access is in `lib/data/services/resibo_database.dart`.
- OCR runs through `lib/data/services/ocr_engine.dart` and `ocr_queue.dart`.
- Storage paths are resolved in `lib/core/utils/archive_paths.dart`.

See `docs/ARCHITECTURE.md`, `docs/DATABASE_SCHEMA.md`, and `docs/DATA_STORAGE.md` for details.

## Developer setup

Prerequisites: Flutter 3.47+, Android SDK, JDK 17.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

For signing and device setup, see `docs/RELEASE_SIGNING.md` and `docs/INSTALLATION_AND_UPDATES.md`.

## Privacy

All data stays on the device. The app has no network permission of its own and does not
upload screenshots or OCR text. Backups are disabled.

See `docs/PRIVACY_AND_SECURITY.md`.

## Known limitations

See `docs/KNOWN_LIMITATIONS.md`.

## License

The app bundles the Manrope font under the SIL Open Font License. See
`assets/licenses/Manrope-OFL.txt`.

ResiboBai is an independently developed personal project built with AI-assisted development using Freebuff.
