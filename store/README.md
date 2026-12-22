# Store submission pack

Boughlight 2.0.1 is prepared for Google Play and the Apple App Store. Store accounts, identity verification and final submission require the owner's credentials; everything else is in this repository.

## URLs

- Privacy policy: https://boughlight.vercel.app/privacy.html
- Support: https://boughlight.vercel.app/support.html
- Web app: https://boughlight.vercel.app

## Google Play

Artifacts and assets:

- Upload bundle: `dist/v2.0.1/Boughlight-2.0.1.aab` (built from this repo with the upload key at `C:/Users/harri/.keys/boughlight-upload.jks`)
- Signed APK for sideloading: `dist/v2.0.1/Boughlight-2.0.1.apk`
- Listing copy: `store/play/listing.md`
- Data safety answers: `store/play/data-safety.md`
- Assets: `store/play/assets/` (512 icon, 1024×500 feature graphic, 1080×1920 screenshots)

Steps:
1. Create or open the app in Google Play Console with package name `studio.boughlight.boughlight`.
2. Enrol in Play App Signing when prompted. Upload `Boughlight-2.0.1.aab` to Internal testing first, install from the test link, then promote to Production.
3. Paste the title, short description and full description from `store/play/listing.md`.
4. Upload `icon-512.png`, `feature-graphic-1024x500.png` and the phone screenshots from `store/play/assets/`.
5. Complete App content: privacy policy URL, no ads, no app access restrictions (no login), Data safety per `store/play/data-safety.md`, content rating (Everyone / PEGI 3), target audience 13+ or general, no government/financial/health features.
6. Submit for review. First review usually takes a few days.

Signing:
- `android/key.properties` is gitignored and points to the upload key. Back up `C:/Users/harri/.keys/boughlight-upload.jks` and `boughlight-upload-credentials.txt`; losing the upload key without Play App Signing recovery means you cannot update the listing.
- Rebuild with `flutter build appbundle --release --no-pub`. Without `android/key.properties` the Gradle release build falls back to the debug key for local testing only.
- The upload key is an upload key only. Google Play App Signing holds the app signing key.

## Apple App Store

The iOS project builds through Swift Package Manager (no Podfile). A macOS GitHub Actions workflow compiles an unsigned archive; run 50960570198 passed on macOS 15 with Flutter 3.47.4 (3m48s).

- Workflow: `.github/workflows/ios-build.yml` (Actions → iOS build check → Run workflow)
- Bundle ID: `studio.boughlight.boughlight`
- Privacy manifest: `ios/Runner/PrivacyInfo.xcprivacy` (no tracking, no collected data)
- Listing copy: `store/appstore/listing.md`
- Assets: `store/appstore/assets/` and `store/appstore/screenshots/`

Steps:
1. Join the Apple Developer Program and register App ID `studio.boughlight.boughlight` in Certificates, Identifiers & Profiles.
2. Create the app in App Store Connect with the name, subtitle, description, keywords and URLs from `store/appstore/listing.md`.
3. On a Mac with Xcode, open `ios/Runner.xcworkspace`, select the Runner target, set your Team, and archive (Product → Archive). Alternatively connect the repo to Xcode Cloud or run the workflow on a Mac with signing secrets.
4. Upload the archive to App Store Connect, test with TestFlight, attach the 6.7-inch screenshots and submit for review.
5. Add the privacy policy URL `https://boughlight.vercel.app/privacy.html` and support URL `https://boughlight.vercel.app/support.html`.

Without an Apple Developer account or macOS signing certificate, an IPA cannot be signed or uploaded from this Windows host. The workflow is there to verify the iOS build compiles; signing and upload are the only remaining Apple steps.
