# AGENTS.md — 净界 (ClearAsset)

> Open-source, 100% local-first personal net-worth snapshot tracker for Android & iOS (`com.clearasset.app`, MIT). Stack: Flutter `3.50.3` / Dart `3.14.3`, Riverpod 3, Drift (SQLite), `fl_chart`.

## Build, Codegen & Verification Commands
- Install deps: `flutter pub get` (if a regional mirror rewrites `pubspec.lock`, restore URLs to `https://pub.dev`).
- Drift codegen: `dart run build_runner build --delete-conflicting-outputs`
- Static check (must pass with 0 issues): `flutter analyze --no-pub`
- Test suite (must pass 100%): `flutter test --no-pub`

## Architecture & Code Guardrails
- **Integer-Cent Invariant**: Store and calculate all balances, deltas, and back-calculations strictly in integer cents (`int`). Never use floating-point arithmetic (`double`) for money.
- **100% Offline & Zero Storage Permissions**: Never add `INTERNET` to release `AndroidManifest.xml`, keep `android:allowBackup="false"`, and never add `MANAGE_EXTERNAL_STORAGE`. Use Android SAF / iOS Files via `BackupFilePort` (`FileType.any` + `FilePicker.saveFile`).
- **UI Package**: Import `package:material_ui/material_ui.dart` across widgets (avoid `package:flutter/material.dart`).
- **Domain Model**: Exactly 3 fixed macro categories (`liquid`, `investment`, `liability`). Intraday balance edits and CSV/XLSX imports strictly collapse per local calendar day (`YYYY-MM-DD`).

## Release, CI & Signing Invariants
- **Fixed Android Release Key**: Keystore alias `clearasset`; public cert SHA-256 `38:F0:2B:D2:3E:10:3A:AA:7B:BA:27:5C:DB:21:29:25:E9:F0:97:1E:43:58:A3:A5:EA:EB:F9:4E:1D:2D:7A:84`.
- **NEVER** regenerate/replace the release keystore or overwrite the 4 signing GitHub Secrets (`CLEARASSET_KEYSTORE_BASE64`, `CLEARASSET_KEYSTORE_PASSWORD`, `CLEARASSET_KEY_PASSWORD`, `CLEARASSET_KEY_ALIAS`), or users will hit signature-conflict failures on upgrade.
- **NEVER** commit `*.jks`, `*.keystore`, `android/key.properties`, plaintext secrets, password hints, or personal local filesystem paths.
- Keep `android/app/build.gradle.kts` & `.github/workflows/ci.yml` debug fallback intact so fork PRs still build without secrets.
- Verify signed APKs via `apksigner verify --print-certs <apk>` (v2/v3 signing; do not use `keytool -printcert -jarfile`). iOS CI (`build-ios-unsigned`) outputs an unsigned `.ipa`.

## Cross-Agent Memory & Sync Protocol
- **Permanent rules & invariants**: `AGENTS.md` (this file, keep `<= 100` lines).
- **Architecture decisions**: `.memory/decisions.md`
- **Current milestone & handoff**: `.memory/progress.md`
- **CI / signing / release / ops log** (shared with release agents such as Doubao): `AGENT_OPERATIONS.md` — prepend newest entries at the top following its redaction rules and entry template.
