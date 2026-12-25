# M07 — Bundled Latin OCR test report

Date: 2026-12-25
Workspace: `C:\Projects\ResiboBai` (Windows 11, Git Bash)
App source: `10_Application_Source/resibobai/`

## Implemented

- `lib/data/services/ocr_engine.dart`: `OcrEngine` contract and
  `MlKitOcrEngine` using `google_mlkit_text_recognition` 1.0.3 with
  `TextRecognizer(script: TextRecognitionScript.latin)`; recognizer is closed
  when the queue is disposed.
- `lib/data/services/ocr_queue.dart`: sequential foreground worker. The
  database `pending` rows are the durable queue; one job runs at a time while
  the app is active. `start()` resets interrupted `processing` rows to
  `pending`, then drains. Claim, recognize, commit text + normalized text +
  rule category, or `no_text` when trimmed text is empty. Failures use fixed
  sanitized codes (`ocr_failed`, `image_missing`) and keep previous recognized
  text and category. Failed rows wait for an explicit retry (`retry(id)`);
  there is no automatic retry loop. Late results are discarded when the row
  is deleting or gone (conditional DB updates).
- `lib/main.dart`: loads the bundled keyword dictionary, creates the OCR
  queue with the real ML Kit engine, passes it through `AppDependencies` and
  starts it after startup reconciliation.
- `lib/ui/screenshot_details/details_screen.dart`: failed OCR now shows the
  approved "Retry text recognition" action when the queue is available.

## Bundled model verification (host)

- Plugin Gradle dependency: `com.google.mlkit:text-recognition:16.0.1`
  (bundled model), not the Play Services downloadable variant. Checked in the
  installed plugin source `google_mlkit_text_recognition-1.0.3/android/build.gradle`.
- Debug merged manifest contains ML Kit registrars
  (`com.google.mlkit.vision.text.internal.TextRegistrar`,
  `MlKitComponentDiscoveryService`) and the library's `INTERNET` and
  `ACCESS_NETWORK_STATE` permissions. No app-declared network permission.

## Commands and results (host)

| Check | Command | Result |
|---|---|---|
| Analyze | `flutter analyze` | "No issues found!" exit 0 |
| Tests | `flutter test` | "All tests passed!" (92 tests after M09; M07 adds 8) exit 0 |
| Debug build | `flutter build apk --debug` | Built `app-debug.apk`, exit 0 |

Host tests cover: sequential processing and rule application; failure
sanitization and no auto-retry; explicit retry preserving a manual category;
failed retry keeping previous text and searchability; interrupted
`processing` reset on start; missing archive file handling without calling
the engine; late OCR result rejected after deletion starts; details retry UI
recovery. The engine is a fake in host tests; real ML Kit recognition is
device-only.

## Physical-device checks — NOT PERFORMED

- Fresh install in airplane mode with the bundled Latin model: NOT PERFORMED.
- Real recognition on device screenshots and the synthetic fixture images:
  NOT PERFORMED (no OCR text was fabricated or asserted).
- Retry, process interruption/kill recovery and recognizer resource behavior
  on-device: NOT PERFORMED.
- Verification of actual network behavior in airplane mode: NOT PERFORMED.
