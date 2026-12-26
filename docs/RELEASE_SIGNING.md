# Release signing (ResiboBai)

ResiboBai ships as a debug-signed APK until a release key is created. Production
signing keys are never generated or stored by the project tooling.

## Prerequisites

- JDK 17 (bundled with Android Studio) on PATH.
- Android SDK with build tools.
- A private, backed-up keystore. Create it once and store it outside the
  repository.

## Create the keystore (owner only, run locally)

```
keytool -genkeypair -v \
  -keystore resibobai-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias resibobai
```

Store the keystore and passwords in a password manager. Never commit them.

## Configure the build

Create `10_Application_Source/resibobai/android/key.properties` (gitignored):

```
storePassword=<keystore password>
keyPassword=<key password>
keyAlias=resibobai
storeFile=../../resibobai-release.jks
```

`storeFile` is relative to `android/app/`. Keep the keystore outside the repo.

## Build a signed release

```
cd 10_Application_Source/resibobai
flutter build apk --release
flutter build appbundle --release
```

`android/app/build.gradle.kts` reads `key.properties` when present and falls back
to debug signing otherwise. Verify the signed APK with:

```
apksigner verify --print-certs app-release.apk
```

## Security notes

- `key.properties`, `*.jks`, `*.keystore` and `*.p12` are gitignored.
- Losing the keystore prevents updates to the same application ID. Back it up.
- Do not share the keystore or passwords in chat, issues or commits.
- The release build enables R8 minification and resource shrinking. Verify OCR,
  import, search and folder flows on a device after any signing or build change.