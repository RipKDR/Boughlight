# Continuation

Repository: C:/Users/harri/Documents/GitHub/Boughlight (`main`, public).
Published web build: https://boughlight.vercel.app
Current version: 2.0.1+3 (versionCode 3)

## Requested outcome
Build and publish a personal, offline Christmas wallpaper studio for Windows, Android, iPhone and browser; make the repo public and make the app ready for Google Play and the App Store.

## Done and evidenced (2.0.1 store readiness)
- Repo visibility changed to PUBLIC; homepage https://boughlight.vercel.app.
- 41 Dart tests pass; analyzer and formatting clean; GitHub Actions CI run 50960570213 passed.
- iOS: unsigned archive built on GitHub Actions macOS 15 with Flutter 3.47.4 (run 50960570198, 3m48s). Added `ios/Runner/PrivacyInfo.xcprivacy`, `ITSAppUsesNonExemptEncryption=false`, CFBundleName Boughlight, and added privacy manifest to Xcode Resources.
- Android: upload keystore created at `C:/Users/harri/.keys/boughlight-upload.jks` (credentials backup in `boughlight-upload-credentials.txt`); `android/key.properties` gitignored; `android/app/build.gradle.kts` uses release signing when key.properties exists, debug fallback otherwise. Signed AAB built: 49.9 MB, versionCode 3, versionName 2.0.1, targetSdk 36; signed APK 51.4 MB installed on Pixel 9 API 35 emulator after uninstalling debug build and launched.
- Windows: rebuilt 2.0.1 via Ninja script; live desktop behavior verified on 2.0.0 binary (apply behind icons, stop restores wallpaper, PNG export).
- Web: privacy.html and support.html added and deployed; production pages verified.
- Store pack: `store/README.md`, `store/play/listing.md`, `store/play/data-safety.md`, Play assets (`store/play/assets/`), App Store listing (`store/appstore/listing.md`), 1024 icon and six 1290x2796 screenshots (`store/appstore/`).
- GitHub Actions: `.github/workflows/ci.yml` and `.github/workflows/ios-build.yml`; both passed on commit 434c397.

## Remaining owner-gated store steps
- Google Play: create/access Play Console account, enrol Play App Signing, upload `dist/v2.0.1/Boughlight-2.0.1.aab`, paste listing, upload assets, complete Data safety/content rating, submit.
- Apple: Apple Developer Program membership, register App ID `studio.boughlight.boughlight`, create App Store Connect record, sign archive in Xcode with Team, upload/TestFlight, attach screenshots/listing, submit. An IPA cannot be signed on Windows.
- Signing keys are intentionally outside git. Back up `C:/Users/harri/.keys/boughlight-upload.jks` and credentials.

## Verification commands
- `flutter test --no-pub -r compact --concurrency=2`
- `flutter analyze --no-pub`
- `flutter build appbundle --release --no-pub`
- `flutter build apk --release --no-pub`
- `gh run view 50960570198` (iOS build check)
- Public health: `curl -fsSIL https://boughlight.vercel.app/`
