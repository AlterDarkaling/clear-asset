# Project Progress (`.memory/progress.md`)

- **Current Version**: `1.1.0+3` (`pubspec.yaml`), tagged & released on `origin/main`.
- **Verified State**:
  - Local static analysis & tests (`flutter analyze --no-pub`, `flutter test --no-pub`): 0 analyzer issues, 144/144 tests passing (commit `aeafc63`).
  - Release signing & CI (`dbf7dd3` / tag `v1.1.0`, documented in `cf64bb0`): fixed Android release keystore SHA-256 `38:F0:2B:...7A:84` verified; Android arm64 APK, Android universal APK, and iOS unsigned IPA published on GitHub Releases.
- **Open Items / Optional Next Steps**:
  - Push latest doc governance commit to `origin/main` (handled by user / ops agent).
  - Real-device verification on OPPO Find X9 of `v1.1.0` clean install, ColorOS SAF `.json`/`.csv`/`.xlsx` picker, Qianji-style category picker, and authentic brand logos.
  - Optional future: Apple Developer signing / TestFlight pipeline if iOS distribution moves beyond unsigned IPA.
