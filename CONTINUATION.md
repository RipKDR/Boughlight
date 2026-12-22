# Continuation

Repository: C:/Users/harri/Documents/GitHub/Boughlight (`main`).
Published web build: https://boughlight.vercel.app

## Requested outcome
Build and self-review a personal, offline Christmas wallpaper studio for Windows, Android, iPhone and browser; publish it.

## Done and evidenced
- 27 Dart tests pass; `flutter analyze` and `dart format --set-exit-if-changed` are clean. Final blind audit returned no findings.
- Windows: release built with MSVC/CMake/Ninja. Ran binary, applied live layer behind icons, saved 2560x1440 PNG, stopped layer and confirmed default wallpaper returned, reopened and verified autosaved Cactus scene persisted. Impeller is disabled on Windows after it grew to ~4-7 GB working set on this Intel GPU; Skia held ~200-300 MB.
- Android: final release APK rebuilt (50.2 MB). Installed on Pixel 9 API 35 emulator using `-gpu host`. UI rendered, PNG saved to Pictures/Boughlight (1.36 MB), live wallpaper preview rendered and applied to Home screen; `dumpsys wallpaper` shows BoughWallpaper and home screenshots changed between frames.
- Web: local Chrome/WebKit editor, drawing, photo, offline and export flows pass. Production Vercel project `boughlight` is READY and aliased to https://boughlight.vercel.app; desktop flow and WebKit offline reload after activation pass.
- Review findings fixed: shared caption validation, per-tab localStorage conflict guard, bounded landscape for empty/extreme canvases, capacity validation before closing keepsake maker, tree-aware decor repaint, keyboard photo reframe sliders. Maker drawing uses raw pointers plus scroll locking.
- Artifacts under ignored `dist/`: Boughlight-Windows-x64-1.0.0.zip, Boughlight-1.0.0.apk, Boughlight-Web-1.0.0.zip, Wallpapers/*.png, Boughlight-motion.mp4, SHA256SUMS.txt.

## Unresolved
- iOS source and project are present (WallpaperWriter.swift Live Photo writer); no Xcode/macOS on host, so build, device run and Photos eligibility are not verified.
- Windows build on this host needs the Ninja workaround in README because Visual Studio workload metadata is incomplete; `/wd4100` in windows/CMakeLists.txt fixed Ninja quoting.
- Android APK uses debug signing; Windows binary is unsigned.

## Exact verification commands
- `flutter test --no-pub -r expanded --concurrency=2`
- `flutter analyze --no-pub`
- Windows local script: `C:/Users/harri/AppData/Local/hermes/cache/scratch/boughlight-win-build.cmd`
- Android test script: `uv run --no-project python C:/Users/harri/AppData/Local/hermes/cache/scratch/bough-android-test.py`
- Public health: `curl -fsSIL https://boughlight.vercel.app/`
