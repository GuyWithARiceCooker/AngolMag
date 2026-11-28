# AngolMag Android 0.1.0 - debug-signed test build

- The APK is stored as base64 text split into 22 parts (`angolmag-0.1.0-android-release.apk.b64.part00` ... `part21`), because the GitHub connector can only write text and caps request size.
  Restore: `cat angolmag-0.1.0-android-release.apk.b64.part* | base64 -d > angolmag-0.1.0-android-release.apk`
- SHA-256 of the restored APK: `ea220b9539de2fd627974867d6cd3fabd0ec59375d7b73a0d5eed01ee307bf51` (24,272,899 bytes). Verify with `sha256sum`.
- Signed with the Android **debug** key. NOT for Google Play.
- Package `io.github.nameweird.angolmag`, versionName 0.1.0 (versionCode 1), minSdk 21, targetSdk 33, compileSdk 34.
- ABIs: arm64-v8a, armeabi-v7a, x86_64.
- Built with Flutter 3.19.6 (Dart 3.3.4), AGP 7.3.0, Gradle 7.6.3, JDK 17: `flutter build apk --release`.
- Sideload: allow "install unknown apps" on the phone, then open the restored APK.
- Launcher icons under `android/` are stored as `*.png.b64`; before building run: `find android -name '*.png.b64' | while read f; do base64 -d "$f" > "${f%.b64}"; done`
- A proper GitHub Release (pre-release tag with the APK as an asset) could not be created: the available connectors have no create-release/upload-asset/create-tag tool and `gh` is not logged in on the box.
