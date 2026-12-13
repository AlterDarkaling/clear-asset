# Agent Operations Log

> 本文件是跨 Agent 的操作同步日志。每个 Agent 完成涉及仓库结构、CI、签名、发布等影响后续工作的改动后，在此追加一条记录（新记录放最上面）。**严禁在本文件写入任何明文密码、keystore 内容或私钥。**

---

## 2026-12-13 · Android 固定 release 签名改造 + v1.1.0 重发布（Doubao 主 Agent）

### 背景
- v1.1.0 首次发布后，用户覆盖安装报「签名冲突」。根因：release 构建此前使用 Flutter 模板默认的 **debug 签名**，而 GitHub Actions 每次构建临时生成不同的 debug keystore，导致每版 CI 产物签名互不相同，无法覆盖升级。
- 经用户同意，改为固定 release keystore 签名，并重出 v1.1.0。

### 本次改动
1. **生成固定 keystore**（PKCS12，RSA 2048，有效期 10000 天，alias `clearasset`）
   - 文件：`android/app/clearasset-release.jks`（已 gitignore，**不入库**）
   - 证书 SHA256：`38:F0:2B:D2:3E:10:3A:AA:7B:BA:27:5C:DB:21:29:25:E9:F0:97:1E:43:58:A3:A5:EA:EB:F9:4E:1D:2D:7A:84`
2. **本地签名配置**：`android/key.properties`（已 gitignore，含 store/key 密码，storeFile 相对 `android/app/` 解析）
3. **`android/app/build.gradle.kts`**：存在 `android/key.properties` 时用 `release` signingConfig，否则回退 debug（保证 fork PR 仍可构建）。
4. **`.github/workflows/ci.yml`**：
   - `analyze-test-build` 新增「Set up Android release signing」步骤：从 Secrets 解码 keystore 并生成 key.properties；Secrets 缺失时回退 debug 签名。
   - release notes 生成脚本对 `v1.1.0` 追加一次性「卸载重装」提示（其他 tag 不受影响）。
5. **`.gitignore`**：新增 `/android/key.properties`、`*.jks`、`*.keystore`。
6. **GitHub Secrets**（仓库 AlterDarkaling/clear-asset，已配置）：
   - `CLEARASSET_KEYSTORE_BASE64`：keystore 文件的 base64
   - `CLEARASSET_KEYSTORE_PASSWORD` / `CLEARASSET_KEY_PASSWORD`：store 与 key 密码（两者相同）
   - `CLEARASSET_KEY_ALIAS`：`clearasset`
7. **重发布 v1.1.0**：删除旧 debug 签名的 Release 与 tag，提交本次改动后在最新 main 重打 `v1.1.0` 标签触发 CI 重建重发布。

### 密码与密钥的存放位置（不要写进任何入库文件）
- 明文密码：本地 `android/key.properties`（gitignored）+ GitHub Secrets；已当面告知用户。
- keystore 本体：本地 `android/app/clearasset-release.jks` + GitHub Secrets（base64）。**丢失即无法再覆盖升级，务必让用户异地备份。**

### 对后续 Agent 的重要约束
- **永远不要**重新生成或替换这把 keystore / 修改 Secrets 中的签名材料，否则所有老用户又要卸载重装。
- **永远不要**把 `*.jks`、`key.properties` 提交进 git；提交前确认 gitignore 生效。
- 用户从旧 debug 签名版本升级到固定签名 v1.1.0 需**一次性**卸载重装（先在旧版导出 .json 备份，装新版后导入）；v1.1.0 之后的版本可直接覆盖升级。
- iOS 仍为未签名 IPA（`build-ios-unsigned` job），本次未改动；如将来做 iOS 正式签名/TestFlight，另行记录。
- 验证 APK 签名方法：`apksigner verify --print-certs <apk>`（本机 `E:\Android\Sdk\build-tools\36.0.0\apksigner.bat`），SHA-256 应与上方指纹一致。**注意**：APK 仅含 v2/v3 签名，`keytool -printcert -jarfile` 会报 "Not a signed jar file"，不可用。
- 重出的 v1.1.0 已验证：arm64 APK Signer SHA-256 = `38f02bd2…7a84`，与 keystore 一致；CI 三个 job（Android 8m52s / iOS 5m20s / release 34s）全部通过。