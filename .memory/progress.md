# Project Progress (`.memory/progress.md`)

- **Current Version**: `1.2.0+4` (`pubspec.yaml`), implemented & committed locally on `main` (ready for release push/tag by user or Doubao).
- **Verified State**:
  - Local static analysis & tests (`flutter analyze --no-pub`, `flutter test --no-pub`): 0 analyzer issues, 155/155 tests passing.
  - Lockfile hygiene: `pubspec.lock` verified clean (`https://pub.dev` only, zero mirror URLs).
  - Key v1.2.0 additions: official SVGs for JD/e-CNY/WeChat/Alipay sub-brands, SQLite schema v2 `includeInTotal` unified exclusion, Qianji `平账` balance extraction & continuous `previousCents` import history, liability-inclusive default `netWorth` analytics & single-row 5-segment range bar, and `总结` (`按月` / `按年` + quick year-month picker).
- **Open Items / Optional Next Steps**:
  - Push `main` and push/create `v1.2.0` release tag on GitHub (delegated to Doubao / user, following `AGENT_OPERATIONS.md`).
  - Real-device verification on OPPO Find X9 of `v1.2.0` upgrade from `v1.1.0` (schema v1 -> v2 in-place upgrade, APK signature compatibility), Qianji `平账` import history, and yearly summary & picker sheet.
  - Optional future: Apple Developer signing / TestFlight pipeline if iOS distribution moves beyond unsigned IPA.
