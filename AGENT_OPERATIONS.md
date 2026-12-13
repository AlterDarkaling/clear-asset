# Agent Operations Log

> Cross-agent operations log for CI, release tags, signing config, secrets schema, and repo-level infra changes.
> Permanent engineering & signing guardrails live in [AGENTS.md](AGENTS.md). Prepend new entries at the top.

## Scope & Redaction Rules
- **Who logs here**: Any dev or release/ops agent (e.g., Antigravity, Doubao) changing CI workflows, signing config, GitHub Secrets schema, bundle IDs, or release artifacts.
- **Never include**: Plaintext passwords, private keys, keystore file contents, password-relationship hints (such as whether two secrets share a value), personal local disk paths, or chat-specific remarks.
- **Required format**:
  ```markdown
  ## YYYY-MM-DD · <Summary> (<Agent/Role>)
  ### Scope & Reason
  ### Changes
  ### Verification
  ### Follow-ups / Notes
  ```

---

## 2026-12-13 · Android Fixed Release Signing & v1.1.0 Re-release (Doubao Ops Agent)

### Scope & Reason
- Initial `v1.1.0` builds failed in-place upgrade over previous releases because release APKs fell back to Flutter's ephemeral CI debug keystore, producing mismatched signatures on every run.
- Switched release builds to a fixed release keystore so `v1.1.0` and all future Android releases upgrade cleanly in place.

### Changes
1. **Release Keystore (`clearasset`)**: Generated PKCS12 RSA-2048 keystore (10,000-day validity), stored locally at gitignored `android/app/clearasset-release.jks` and configured via gitignored `android/key.properties`. Public certificate SHA-256 fingerprint: `38:F0:2B:D2:3E:10:3A:AA:7B:BA:27:5C:DB:21:29:25:E9:F0:97:1E:43:58:A3:A5:EA:EB:F9:4E:1D:2D:7A:84`.
2. **Gradle & CI Fallback**: Updated `android/app/build.gradle.kts` to use `release` signing config when `android/key.properties` exists, falling back to `debug` when absent (e.g., fork PRs). Updated `.github/workflows/ci.yml` (`analyze-test-build`) to materialize the keystore and `key.properties` from GitHub Secrets when configured, and appended a one-time clean-reinstall note for `v1.1.0` release notes.
3. **Git Ignore Rules**: Added `/android/key.properties`, `*.jks`, and `*.keystore` to `.gitignore`.
4. **GitHub Secrets Schema** (`AlterDarkaling/clear-asset`): Provisioned `CLEARASSET_KEYSTORE_BASE64`, `CLEARASSET_KEYSTORE_PASSWORD`, `CLEARASSET_KEY_PASSWORD`, and `CLEARASSET_KEY_ALIAS`.
5. **Re-released `v1.1.0`**: Replaced the prior debug-signed `v1.1.0` tag/release on commit `dbf7dd3`.

### Verification
- Verified `ClearAsset-v1.1.0-android-arm64.apk` via `apksigner verify --print-certs <apk>`: signer SHA-256 matched `38f02bd2…7a84`. (Use `apksigner` instead of `keytool -printcert -jarfile`, as APK v2/v3 signatures do not use JAR v1 manifests.)
- All CI jobs (`analyze-test-build`, `build-ios-unsigned`, `release`) passed cleanly.

### Follow-ups / Notes
- Users migrating from debug-signed `v1.0.x` must export `.json` backup, uninstall once, install `v1.1.0+`, and restore; subsequent upgrades install in place.
- Back up the keystore and its secrets securely offline outside the repository. Never regenerate the keystore.
