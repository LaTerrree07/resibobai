# ResiboBai

Offline-first screenshot organizer for Android.

ResiboBai keeps screenshots searchable without cloud access. It imports images from
the device photo picker, runs on-device OCR, categorizes them, and stores them in
a local SQLite database.

ResiboBai is an independently developed personal project built with
AI-assisted development using Freebuff.

## Features

- Import screenshots through the Android system photo picker.
- On-device OCR with Google ML Kit (offline).
- Automatic categorization using a bundled keyword dictionary.
- Full-text search across OCR text, filenames, categories, folders, notes and
  legacy metadata.
- Nested folders, favorites and personal notes.
- Category, folder and date filters.
- Batch select, move, favorite and delete.
- Exact duplicate detection.
- Light, dark and system themes.
- Manrope typography.

## Tech stack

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

## Setup

Prerequisites: Flutter 3.47+, Android SDK, JDK 17.

```
cd 10_Application_Source/resibobai
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

## Privacy

All data stays on the device. The app has no network permission of its own and
does not upload screenshots or OCR text. Backups are disabled.

## Known limitations

See `07_Testing_and_QA/KNOWN_LIMITATIONS.md`.

## License

The app bundles the Manrope font under the SIL Open Font License. See
`10_Application_Source/resibobai/assets/licenses/Manrope-OFL.txt`.