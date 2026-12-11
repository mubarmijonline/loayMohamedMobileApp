# Building the Android release

How the Play release of Loay Motawie (`com.loaymohamed.app`) is built and
signed. No keys or passwords are in this repository; they are handed over
separately.

## Signing

Play App Signing is on: Google holds the app signing key, and every upload
must be signed with the registered **upload key**.

- Upload key fingerprint, as Play shows it under Setup → App signing:
  SHA1 `F4:91:B5:73:F2:07:29:B3:C8:93:77:F5:B2:6D:E6:8C:3C:AC:A7:B5`.
- `android/app/build.gradle.kts` reads `android/key.properties`
  (`rootProject.file("key.properties")`, where the root project is
  `android/`). The file is gitignored; copy `android/key.properties.example`
  and fill in:

  ```properties
  storePassword=...
  keyPassword=...
  keyAlias=...
  storeFile=/absolute/path/to/upload-keystore.jks
  ```

  `storeFile` must be an absolute path: Gradle does not expand `~`.
- Without `key.properties` the release build is signed with the debug key
  and Play rejects it. Check every bundle before uploading:

  ```bash
  keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab | grep SHA1
  ```

  It must print the fingerprint above (or the new upload key's, after an
  upload key reset).

Nothing else is local: `main` holds the whole signing configuration.

## Build

```bash
flutter build appbundle --release -t lib/main_prod.dart
# -> build/app/outputs/bundle/release/app-release.aab
```

`-t lib/main_prod.dart` is required: without it Flutter builds `lib/main.dart`,
the development flavour.

The versionCode is the build number in `pubspec.yaml` (`version: 1.0.5+N`).
Each upload needs a higher one than anything Play has seen; check Play
Console → App bundle explorer before building.

## Toolchain the last release was built with

| | |
|---|---|
| Flutter | 3.32.4, stable (Dart 3.8.1) |
| Android Gradle Plugin | 8.7.3 |
| Gradle | 8.12 (wrapper is committed) |
| Kotlin | 2.1.0 |
| Java | 21 (Android Studio's bundled JBR) |
| compileSdk / targetSdk | 36, pinned; Play requires 36 since 31 August 2026 |

## Release history

| versionCode | Built from | Date | Track |
|---|---|---|---|
| 10 (1.0.5) | `7793120` | 2026-09-13 | Internal testing |

`main` is at 1.0.5+14 since then (iOS builds 12 to 14), plus app fixes that
are not on Play yet, among them the parent-portal and phone-field fixes.

## Not needed

The app has no Google sign-in (removed in September 2026) and no
`google-services.json`; push notifications go through OneSignal. There is
nothing to register in a Google Cloud project for Android signing.

## Known build quirk

If the project path contains a space, every release build after the first
can fail with `Failed to create parent directory`, from a dependency file
that stores the escaped path. Delete `build/app` and build again.
