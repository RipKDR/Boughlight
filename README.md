# Boughlight

A personal Christmas wallpaper studio for Windows, Android and the browser. Decorate a tree, draw with light, turn photos and doodles into glass keepsakes, then take it to your home screen. Everything runs on your device.

![Boughlight Home on desktop](docs/screenshots/home-desktop.png)

## What is in the box

- **A living front door** — your latest design, six curated moods and Surprise me. Nothing replaces your work until you choose it; the last six designs are set aside for you.
- **Twelve centrepieces** — Alpine fir, Snow pine, Silk spiral, Orrery, Origami, Cactus, Prism, Sea fan, Sugar house, Night balloon, Evergreen stag and Candelabra.
- **Eleven worlds** — rooftops, a fireside parlour, sugar hills, snowy village, northern lights, apricot dusk, stardust, canyon, under-ice, velvet night and blush morning.
- **36 ornaments** — blown glass, nutcrackers, robins, dried oranges, glass balls, bows, bells, snowflakes and candy canes alongside pickles, flying saucers, ghosts, pizza, rubber ducks, cats, jellyfish and vinyl records.
- **Make it yours** — custom colour mixer, 6 light palettes, 5 garlands, 6 toppers, 6 kinds of weather, size and horizontal composition.
- **Light pen** — draw glowing trails on the tree, or stamp a heart of lights.
- **Ornament bench** — choose a glass shape, one of nine patterns, two colours and initials; draw freehand, mirrored or in snowflake symmetry; or frame a photo. Photos are downsampled to a 224 px circular crop locally; nothing uploads.
- **Undo/redo, autosave and a 12-scene shelf**, plus editable **scene codes** for moving a design between devices. Scene codes with keepsakes contain their pictures — share deliberately.
- **Still exports** — Phone, Tall phone, Desktop, 4K and Square PNGs rendered directly at resolution, without UI chrome. The Finish page previews the design on a lock screen, home screen or desktop; those guides are never included in the PNG.
- **Accessible controls** — keyboard shortcuts, semantic labels, sliders with keyboard support, reduced-motion and high-text-scale layouts, and portrait/landscape support.

![Twelve centrepieces, from Alpine fir to Candelabra](docs/screenshots/collection.png)

| Windows | Android | Browser |
| --- | --- | --- |
| Live wallpaper layer behind desktop icons; reversible stop; PNG export | Live wallpaper service with Android preview picker; PNG export to Pictures/Boughlight | Installable, offline-capable editor; PNG download |

The iPhone edition shares the same editor and exports a still PNG or a 3-second Live Photo through the Photos framework. iOS only animates eligible Live Photos on Lock Screen wake; Home Screen wallpaper animation is not publicly available to apps.

## Try it

- **Web:** [boughlight.vercel.app](https://boughlight.vercel.app) — published production build; works offline after first load.
- **Windows:** unzip `Boughlight-Windows-x64-2.0.1.zip` and run `boughlight.exe`. Windows 10/11 x64.
- **Android:** install `Boughlight-2.0.1.apk` (API 24+), or upload `Boughlight-2.0.1.aab` to Google Play. See `store/README.md`.
- **iPhone:** open `ios/Runner.xcworkspace` on macOS, set a development team, and build to a device. See `store/README.md` for App Store steps; an IPA cannot be signed on Windows.

To apply a design:
- **Windows:** Use wallpaper → Run on my desktop. The layer sits behind icons; existing wallpaper is untouched. Reopen Boughlight to Update my desktop or Stop live wallpaper.
- **Android:** Use → Set live wallpaper → Set wallpaper → pick Home screen. Reapply after further edits.
- **Web:** Use → Save PNG, or Full-screen preview for motion in the tab.
- **iPhone:** Use → Save Live Photo or Save PNG, then set it in Settings → Wallpaper.

## Store submission

The repository includes everything needed for the store handoff:

- **Google Play:** signed AAB build with upload-key signing, 512 px icon, 1024 × 500 feature graphic, 1080 × 1920 screenshots, listing copy and Data safety answers in `store/play/`.
- **Apple App Store:** iOS privacy manifest, export-compliance flag, 1024 px icon, 1290 × 2796 screenshots, listing copy and a macOS GitHub Actions build check in `.github/workflows/ios-build.yml`.
- **Step-by-step guide:** `store/README.md`.
- **Privacy policy:** https://boughlight.vercel.app/privacy.html
- **Support:** https://boughlight.vercel.app/support.html

Store account creation, identity verification and final submission require the owner's Google Play and Apple Developer credentials. Signing keys and passwords are kept outside the repository.

## Verification

Measured on the build host (Windows 11, Flutter 3.47.4, Android SDK 36, Pixel 9 API 35 emulator):

| Check | Evidence |
| --- | --- |
| Dart tests | `flutter test` — 41 passed (home, offer, studio and finish flows, render, tracking, model bounds, persistence, recovery, review regressions, PNG dimensions, Live Photo bridge). |
| Static checks | `dart format --output=none --set-exit-if-changed lib test tool` and `flutter analyze` clean. |
| Windows release (2.0) | Built with MSVC 19.51 / CMake-Ninja (Visual Studio workload metadata on this machine is incomplete for the Flutter wrapper). Launched the release binary, opened Home → Use it as wallpaper → Finish, ran `Run on my desktop` and confirmed the live layer behind desktop icons, then stopped it and confirmed the original desktop wallpaper returned. Saved a 2560 × 1440 PNG (3.87 MB) from the 2.0 Finish page. |
| Windows performance | Disabled Flutter's Windows Impeller path in `windows/runner/main.cpp`; Impeller consumed ~4–7.5 GB working set on the Intel integrated GPU and kept growing. With Skia, the 2.0 release editor held ~0.5 GB and the live host child ~0.5 GB after navigation; no runaway growth during the check, but long-run memory has not been profiled. |
| Android release (2.0) | `flutter build apk --release` succeeded (51.4 MB, test-signed). Installed on Pixel 9 API 35 emulator; Home and Finish rendered with the phone preview, `Set live wallpaper` opened the Android picker and rendered the scene after loading. Applied to Home screen; `dumpsys wallpaper` shows `BoughWallpaper` and the Home screenshot shows the cactus scene behind the icons. |
| Browser (2.0) | Local Chrome at 1440 × 900 and 390 × 844 passed Home → Surprise offer → Studio (Shape, Trim, Light, World) → ornament bench → Finish with no page errors. Saved a 2560 × 1440 PNG download from the 2.0 Finish page. WebKit at 390 × 844 passed offline reload and Home → Studio → Finish with no page errors. Storage conflict detection passed in Chrome. |
| Browser (1.0 suite) | Chrome and WebKit editing, ornament add/delete/duplicate, custom drawing, light pen, photo crop and reuse, weather, reload, 1440 × 3120 PNG downloads, and production alias checks. |
| iPhone | Source syntax, plist and Xcode project membership checked locally; **not compiled or run** — no macOS/Xcode host. Live Photo eligibility depends on iOS. |

![Android Home screen](docs/screenshots/android-home.png)
![Android live preview](docs/screenshots/android-live-preview.png)

## Build from source

Requirements: Flutter 3.47.4 (Dart 3.13), Visual Studio with the Desktop development with C++ workload for Windows, Android SDK 36 + JDK 17+ for Android, Xcode for iOS.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build web --release --no-web-resources-cdn
dart run tool/offline.dart      # generates build/web/offline.js for installable offline use
```

Deploy the generated `build/web` folder (with `offline.js`) to any static HTTPS host.

If Flutter reports your Visual Studio installation is incomplete even though MSVC and CMake are present, use the Ninja path (requires `vcvars64.bat` and CMake):

```bat
call "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
set "CMAKE=C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
"%CMAKE%" -S windows -B build\windows\x64 -G Ninja -DCMAKE_BUILD_TYPE=Release -DFLUTTER_TARGET_PLATFORM=windows-x64
"%CMAKE%" --build build\windows\x64 --target flutter_assemble
"%CMAKE%" --build build\windows\x64 --target install
```

`windows/runner/main.cpp` opts Windows into Skia (`ImpellerSwitch::Disabled`) because of the high-memory Impeller behaviour observed on integrated Intel graphics. Remove that line only after retesting your target hardware.

Regenerate the original launcher icon and splash artwork with `uv run --with pillow python tool/icons.py`.

## Architecture

- `lib/scene.dart`, `art.dart`, `landscape.dart`, `trees.dart`, `ornaments.dart`, `stage.dart` — immutable scene model and single painter shared by editor, thumbnails, wallpaper engines, PNG export and Live Photo frames. Static layers are isolated in `RepaintBoundary` layers; only the atmosphere layer repaints.
- `lib/home.dart`, `studio.dart`, `export.dart` — front door, wallpaper-first editor and Finish page.
- `lib/moods.dart`, `showpieces.dart`, `worlds.dart` — curated moods and shuffles, the newer centrepieces and worlds.
- `lib/maker.dart`, `light_pen.dart`, `shelves.dart`, `style.dart` — ornament bench, light drawing, panels and the design system.
- `lib/storage.dart`, `storage_native.dart`, `storage_web.dart` — atomic save + previous-good recovery; per-tab revision checking on web; serialized writes with retries.
- `lib/platform.dart`, `lib/png_native.dart`, `lib/export.dart` — `studio.boughlight/wallpaper` platform channel, live rendering frame stream, PNG output.
- `android/app/src/main/kotlin/...` — `MainActivity` and `BoughWallpaper`; `WallpaperData` validates, atomically saves snapshots and pushes updates.
- `windows/runner/` — `wallpaper.cpp/.h` reversible desktop host; `Wallpaper` Dart entry point; IPC uses session-local events and auto-deleted snapshots.
- `ios/Runner/WallpaperWriter.swift` — Photos-backed PNG + paired JPEG/H.264 Live Photo writer with cancellation and cleanup.

## Design choices and limits

- All artwork is original vector painting in Dart; no stock assets. Typography uses Fraunces and DM Sans under the SIL Open Font License (licenses in `assets/fonts/`).
- No accounts, analytics, ads, network calls, or cloud storage. The browser build is a static bundle; its service worker caches only Boughlight's own assets.
- Limits per scene: 96 ornaments, 8 unique pictures, 150 light points, 3 MiB JSON snapshot. Input is clamped and validated at the scene boundary.
- Android APK here uses the debug signing key so it can be sideloaded; configure a private release keystore before distributing publicly. Windows binary is unsigned; SmartScreen may warn on other machines.
- Scene limits keep Live Photo frame rendering memory predictable; no continuous iOS home-screen animation is promised.

## License

Original source and artwork © Harrison Ferraro. Font licences are included under `assets/fonts/`. No permission is granted for third-party reuse of artwork without the author's agreement.