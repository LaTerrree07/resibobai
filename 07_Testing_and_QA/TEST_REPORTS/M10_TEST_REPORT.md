# M10 — Archive management and settings test report

Date: 2026-12-25
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/data/services/share_port.dart`: `SharePort` and `SharePlusPort`
  using `share_plus` 13.3.1 (`SharePlus.instance.share(ShareParams(files:
  [XFile(absolutePath)]))`). Sharing runs only from an explicit user action.
- `lib/data/services/deletion_service.dart`: single-item deletion. Marks the
  row `deleting`, deletes only the app-managed archive file, then removes the
  row. Missing archive file is fine. Any failure leaves the row `deleting` so
  startup reconciliation resumes it. Importing rows are refused. Gallery
  originals are never touched.
- `lib/ui/screenshot_details/details_screen.dart`: "Copy extracted text"
  button (only when OCR text is non-empty; copies the original recognized text
  unchanged with success/failure snackbar), AppBar Share action, AppBar
  overflow menu with Delete, confirmation dialog with the approved title and
  honest deletion consequences text, success/failure snackbar and return on
  success.
- `lib/core/utils/byte_format.dart`: deterministic byte-size formatting.
- `lib/core/utils/license_registry.dart`: registers the bundled local
  `assets/licenses/Manrope-OFL.txt` with `LicenseRegistry`.
- `lib/ui/settings/settings_screen.dart`: persisted Light/Dark/System theme,
  real archive storage size and saved screenshot count from the repository,
  storage-unavailable state, privacy text (summary, permissions, deletion,
  uninstall, backup, network), OCR information and offline note, About with
  name, tagline, description and version `0.1.0 (build 1)`, and the licenses
  page showing Flutter/package licenses plus the bundled Manrope OFL notice.
- `lib/main.dart`: registers bundled licenses, creates `SharePlusPort` and
  `ScreenshotDeletionService` in `AppDependencies`.

## Privacy, backup and permission inspection (host)

- App manifest: no permission declarations; `android:allowBackup="false"`,
  `fullBackupContent="@xml/backup_rules"`,
  `dataExtractionRules="@xml/data_extraction_rules"`.
- `backup_rules.xml` excludes root, file, database, sharedpref, external and
  cache domains. `data_extraction_rules.xml` excludes the same domains for
  cloud backup and device transfer, including device_* domains.
- Debug merged manifest includes `INTERNET` and `ACCESS_NETWORK_STATE` from
  the ML Kit libraries, plus ML Kit registrars. The app adds no network
  permission and no gallery/camera/microphone/location/contacts permission.
- Release manifest was not built or inspected (release distribution is
  deferred and not authorized in M00–M11).

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" 110 tests, exit 0 |
| Debug build | `flutter build apk --debug` | Built `app-debug.apk`, exit 0 |

Tests cover: deletion service (row + archive file only, original file
preserved; missing file; file-delete failure leaves `deleting` state and
startup reconciliation completes it; importing row refused); details UI
(original OCR text copied unchanged, copy failure feedback, copy hidden with
no text, share sends archive path only on explicit action, share failure
feedback, delete dialog title/message, cancel keeps item, confirm returns and
reports success, failure reported honestly); settings (byte formatting,
bundled Manrope OFL registered locally, real storage size/count rendering,
storage error state, theme persistence, privacy/OCR/about texts, licenses
page opens and lists Manrope notice).

## Physical-device checks — NOT PERFORMED

- Android share sheet with a real recipient app: NOT PERFORMED.
- Android clipboard paste into another app: NOT PERFORMED.
- Delete confirmation on device with gallery original left untouched:
  NOT PERFORMED.
- Backup/device-transfer and manufacturer backup behavior on a second device:
  NOT PERFORMED.
- Large text, screen reader and landscape checks for new details actions and
  settings sections on device: NOT PERFORMED.
