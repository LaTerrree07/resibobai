# Known limitations (ResiboBai v1.0.0)

- All device and visual QA is pending. Host-side gates pass; physical device
  verification has not been performed.
- Release-build OCR, minification and resource shrinking have not been verified
  on a device.
- No cloud backup or sync; data lives on the device only.
- OCR accuracy depends on image quality and script (Latin only).
- Large archives (thousands of screenshots) have not been benchmarked on device.
- TalkBack and 2x text layouts are tested on host only.
- The app uses debug signing until the owner creates a release keystore.
- No app-store distribution; private beta APK only.