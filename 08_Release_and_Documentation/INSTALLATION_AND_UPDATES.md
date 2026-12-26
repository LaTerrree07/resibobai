# Installation, updates and beta testing

ResiboBai is distributed as a private beta APK. It is not published to any app
store.

## Requirements

- Android 7.0 (API 24) or newer.
- About 200 MB free storage for the app and archive.
- Camera/photo access is not required; the app uses the Android system photo
  picker.

## Install

1. Enable installation from unknown sources for your browser or file manager.
2. Download the APK to the device.
3. Open the APK and confirm the install.
4. Launch ResiboBai. Onboarding runs once.

## Update an existing install

1. Install the new APK over the existing app (`adb install -r` or tap the APK).
2. Existing screenshots, folders, categories, notes and settings are preserved.
   Database migrations run automatically on first launch.
3. Do not clear app data or uninstall between updates unless instructed.

## Uninstall

Uninstalling removes all local data. Export or share any screenshots you need
before uninstalling. There is no cloud backup.

## Beta feedback

Use the bug reporting guide in `07_Testing_and_QA/BUG_REPORTING_GUIDE.md`. Include
the app version, Android version, device model and steps to reproduce.