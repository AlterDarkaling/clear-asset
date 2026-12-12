# 净界（ClearAsset）v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build **净界（ClearAsset）**, an open-source, local-first Android & iOS personal asset snapshot tracker in Flutter with natural-day end-of-day balance aggregation, iOS-inspired frosted-glass Light/Dark dual themes, rich multi-range charts & monthly summaries, built-in bank/platform SVG logos, and a decoupled payday-cycle real expense estimator.

**Architecture:** Feature-first Flutter app backed by a local SQLite database via Drift (`drift` + `drift_flutter`) and reactive Riverpod (`flutter_riverpod`) providers. All monetary math runs in pure Dart domain services using integer cents (`int`) over `(account_id, YYYY-MM-DD)` natural-day snapshots with carry-forward valuation, completely decoupled from UI widgets and from the optional persisted `pay_cycles` real-expense module.

**Architecture Diagram:**

```mermaid
graph TD
    subgraph "Presentation (Flutter + Riverpod)"
        Shell["NavigationShell (3-Tab Frosted Pill)"]
        Home["AssetsHomeScreen + BalanceEditSheet"]
        Analytics["AnalyticsScreen (Trends / Monthly / Payday)"]
        Settings["SettingsScreen + PrivacyLockGate"]
        Theme["AppTheme + SemanticColors + FrostedContainer"]
    end

    subgraph "Domain Services (Pure Dart, Integer Cents)"
        Val["ValuationEngine (Carry-Forward & Sampling)"]
        Month["MonthlySummaryService"]
        Payday["PaydayExpenseService (Weekend Shift & LiquidNet)"]
    end

    subgraph "Data Layer (Local-First SQLite)"
        Repos["Account / Snapshot / PayCycle / Settings / Backup Repos"]
        DB["Drift AppDatabase (6 Tables)"]
        Files["JSON Backup / CSV Export / SVG Assets"]
    end

    Shell --> Home
    Shell --> Analytics
    Shell --> Settings
    Home --> Theme
    Analytics --> Theme
    Settings --> Theme
    Home --> Repos
    Analytics --> Val
    Analytics --> Month
    Analytics --> Payday
    Val --> Repos
    Month --> Val
    Payday --> Val
    Payday --> Repos
    Settings --> Repos
    Repos --> DB
    Repos --> Files
```

**Tech Stack:** Flutter (Impeller), Dart, `drift` (`^2.35.0`), `drift_flutter` (`^0.3.0`), `flutter_riverpod` (`^2.6.1`), `fl_chart` (`^1.3.0`), `flutter_svg` (`^2.5.0`), `local_auth` (`^3.0.0`), `file_picker` (`^13.0.0`), `share_plus` (`^13.0.0`), `path_provider`, `shared_preferences`, `intl`, `uuid`.

**Spec:** [2026-12-12-asset-manager-design.md](file:///e:/Code/Asset%20Manager/docs/superpowers/specs/2026-12-12-asset-manager-design.md)

> [!IMPORTANT]
> **Environment Prerequisite (Observed on 2026-12-12):** `git` (2.51.0) and `JAVA_HOME` (JDK 23) are present, while `flutter` / `dart` are **not yet installed on `PATH`** and `.git` is not yet initialized in `e:\Code\Asset Manager`. Task 1 verifies/installs the Flutter SDK prerequisite before running Flutter commands and initializes Git.

## Global Constraints

- **App Name:** 净界 / ClearAsset (`clear_asset`, bundle/app ID `com.clearasset.app`).
- **Platforms:** Single shared Flutter codebase targeting Android + iOS; 100% local-first offline SQLite, zero network permission required for core usage.
- **Monetary Precision:** Store and calculate all amounts strictly as integer **cents (`int`)**; zero floating-point arithmetic; CNY `¥` single currency formatted with 2 decimal places (`¥42,680.50`) and `FontFeature.tabularFigures()`.
- **Asset Categories (3 fixed semantic macro categories):** `liquid` (流动资金: 微信/支付宝/银行卡/现金), `investment` (投资理财: 基金/股票), `liability` (负债: 信用卡/花呗/借款, stored as non-negative cents and subtracted in net worth).
- **Home Screen Minimalism:** Hero Net Worth card shows Net Worth + eye-mask toggle (`••••••`) + Total Assets / Total Liabilities only (**NO** green monthly delta pill under Net Worth).
- **Explicit Non-Goals (v1):** No transaction-level expense logging, no bulk check-in wizard, no per-account historical trend line chart, no multi-currency exchange rates, no cloud sync server.
- **Visual System:** Light canvas `#F3F5F8` / cards `#FFFFFF` + 1px `#0F172A` (6%); Dark canvas `#0B0E14` / cards `#151A23` + 1px `#FFFFFF` (7%); restrained frosted glass (`sigma 18`, 74% opacity) ONLY on floating bottom pill, sticky header, balance edit sheet, and chart crosshair tooltips.
- **Gain/Loss Semantic Colors:** Default green-up (`#10B981`/`#34D399`) / red-down (`#EF4444`/`#F87171`), switchable in Settings to red-up/green-down via `ThemeExtension` and persisted in JSON backup.
- **Icons & Open Source:** Built-in SVG vector brand logos (WeChat, Alipay, major Chinese banks + generic icons) with dark-mode container adaptation, generic/monogram fallback for custom accounts, MIT `LICENSE` and `NOTICE` third-party trademark disclaimer.

## Review Focus

1. **Monetary input parsing anomalies:** Empty strings, whitespace, thousand-separator commas (`"1,234.50"`), negative numbers (`"-50"`), >2 decimal places (`"12.345"`), and large amounts (`"999999999.99"`) must parse strictly to integer cents or return a clear validation error without float drift — pinned in **Task 2**.
2. **Zero-asset, negative net worth, and single-day new-user edge cases:** A user with `¥0` assets and `¥2,000` credit card debt (`netWorth = -200000`, `debtRatio = >100%` without divide-by-zero) or only 1 recorded snapshot day must render valid charts without leading fake zeros or NaN bounds — pinned in **Task 4** & **Task 9**.
3. **Intraday "左手倒右手" collapse & historical backfill isolation:** Multiple edits to an account on the same day collapse into one end-of-day snapshot; backfilling `2026-12-05` when `2026-12-10` already exists affects `[2026-12-05, 2026-12-09]` only and never clobbers `2026-12-10` — pinned in **Task 3** & **Task 4**.
4. **Payday boundary shifts (leap-year Feb `last_day`, weekend shift crossing month boundary, first-ever cycle):** `paydayRule = last_day` in Feb 2028/2026, `paydayRule = 1` falling on Sunday shifting to previous month's Friday without breaking adjacent cycle contiguity, and missing `StartRefDate` before the user's first snapshot must compute cleanly without crashes or double-counted salary — pinned in **Task 5**.
5. **Corrupt or unsupported JSON backup restore:** Importing malformed JSON, unsupported `schemaVersion > 1`, or invalid enum/foreign-key rows must fail validation cleanly and leave existing SQLite data 100% intact via transaction rollback — pinned in **Task 6**.

---

## File Structure Map

- `pubspec.yaml`, `LICENSE`, `NOTICE`, `README.md`, `.github/workflows/ci.yml` — Flutter dependencies, open-source legal/trademark notices, CI pipeline.
- `lib/main.dart`, `lib/app/app.dart`, `lib/app/navigation_shell.dart` — Entry point, ProviderScope, theme/lifecycle blur shield, 3-tab frosted pill shell.
- `lib/core/utils/date_key.dart`, `lib/core/utils/money_parser.dart` — Local `YYYY-MM-DD` utilities, weekend-to-Friday shift, strict cent parser.
- `lib/core/theme/app_colors.dart`, `lib/core/theme/semantic_colors.dart`, `lib/core/theme/app_theme.dart` — Dual Light/Dark tokens and switchable gain/loss `ThemeExtension`.
- `lib/core/widgets/frosted_container.dart`, `lib/core/widgets/amount_text.dart`, `lib/core/widgets/account_icon.dart` — Reusable frosted glass wrapper, tabular masked money text, built-in SVG brand logo widget.
- `lib/domain/models/asset_category.dart`, `lib/domain/models/valuation_models.dart` — Fixed 3 macro categories & immutable analytics value objects.
- `lib/data/db/app_database.dart` (+ `.g.dart`) — Drift SQLite schema (6 tables) with `AppDatabase(QueryExecutor)` test constructor & `AppDatabase.defaults()`.
- `lib/data/repositories/{account,snapshot,pay_cycle,settings,backup}_repository.dart` — Data access, invariants, JSON backup & CSV export.
- `lib/domain/services/{valuation_engine,monthly_summary_service,payday_expense_service}.dart` — Carry-forward valuation, sampling, monthly summary, payday real-expense math.
- `lib/features/assets/{assets_providers,assets_home_screen,balance_edit_sheet,account_form_screen}.dart` — Home screen, single-account frosted edit sheet, account CRUD/archive.
- `lib/features/analytics/{analytics_providers,analytics_screen}.dart` & `lib/features/analytics/widgets/{trend_structure_tab,monthly_summary_tab,payday_expense_tab}.dart` — 3-segment Analytics center.
- `lib/features/settings/{settings_providers,settings_screen,archived_accounts_screen,privacy_lock_gate}.dart` — Settings, archive restore, biometric lock & app-switcher privacy curtain.
- `assets/icons/brands/*.svg` — Built-in vector logos for WeChat, Alipay, major Chinese banks, and generic category icons.

---

### Task 1: Environment Verification, Git Init & Flutter Project Scaffolding

**Files:**
- Create: `pubspec.yaml`, `analysis_options.yaml`, `lib/main.dart`, `test/smoke_test.dart`
- Modify: `android/app/src/main/kotlin/com/clearasset/app/MainActivity.kt`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`
- Create: `LICENSE`, `NOTICE`, `README.md`, `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: None
- Produces: Bootstrapped Flutter workspace (`clear_asset`), configured dependencies, `FlutterFragmentActivity` Android entry point for `local_auth` v3, iOS `NSFaceIDUsageDescription`, open-source legal files, and Git repository on `main`.

- [ ] **Step 1: Verify Flutter SDK & initialize Git**
  Run: `flutter --version` (if missing, install Flutter stable SDK via `winget install Google.Flutter` or official archive and add `flutter/bin` to `PATH` before proceeding; verify `flutter doctor -v`). Then initialize Git:
  ```powershell
  git init -b main
  ```
  Expected: `flutter --version` prints Flutter 3.x / Dart 3.x; `git status` succeeds.

- [ ] **Step 2: Scaffold Flutter project and configure `pubspec.yaml`**
  Run: `flutter create --org com.clearasset --project-name clear_asset --platforms android,ios .`
  Configure `pubspec.yaml` with dependencies: `flutter_riverpod`, `drift`, `drift_flutter`, `sqlite3_flutter_libs`, `fl_chart`, `flutter_svg`, `local_auth`, `file_picker`, `share_plus`, `path_provider`, `shared_preferences`, `intl`, `uuid`, and dev dependencies: `drift_dev`, `build_runner`, `flutter_lints`. Declare `assets: - assets/icons/brands/`.
  Run: `flutter pub get`
  Expected: Exit 0 with resolved `pubspec.lock`.

- [ ] **Step 3: Configure Android/iOS platform hooks for `local_auth` v3 and app display name**
  - In `android/app/src/main/kotlin/com/clearasset/app/MainActivity.kt`, extend `FlutterFragmentActivity` instead of `FlutterActivity`.
  - In `android/app/src/main/AndroidManifest.xml`, set `android:label="净界"` and add `android.permission.USE_BIOMETRIC` (no `INTERNET` permission in release manifest).
  - In `ios/Runner/Info.plist`, set `CFBundleDisplayName` to `净界` and add `NSFaceIDUsageDescription` (`"用于解锁查看您的个人资产数据"`).

- [ ] **Step 4: Create open-source governance files & CI workflow**
  - Create `LICENSE` (MIT License).
  - Create `NOTICE` declaring third-party bank/payment platform logos belong to their respective trademark owners and are included solely for personal account identification.
  - Create `README.md` with project overview, local-first privacy statement, build/test commands, and notice link.
  - Create `.github/workflows/ci.yml` running `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter analyze`, `flutter test`, and Android debug APK build.

- [ ] **Step 5: Write and run starter smoke test**
  Create `test/smoke_test.dart` verifying `flutter_test` boots `MaterialApp`.
  Run: `flutter analyze; flutter test test/smoke_test.dart`
  Expected: `No issues found!` and `All tests passed!`.

- [ ] **Step 6: Commit**
  ```powershell
  git add .
  git commit -m "chore: bootstrap ClearAsset Flutter project with platform configs and CI"
  ```

---

### Task 2: Core Value Utilities & Domain Models

**Files:**
- Create: `lib/core/utils/date_key.dart`
- Create: `lib/core/utils/money_parser.dart`
- Create: `lib/domain/models/asset_category.dart`
- Create: `lib/domain/models/valuation_models.dart`
- Test: `test/core/utils/date_key_test.dart`
- Test: `test/core/utils/money_parser_test.dart`

**Interfaces:**
- Consumes: Dart SDK (`dart:core`)
- Produces:
  - `DateKey`: `static String format(DateTime dt)`, `static DateTime parse(String key)`, `static String today({DateTime? now})`, `static String addDays(String key, int days)`, `static String monthEnd(int year, int month)`, `static String shiftWeekendToFriday(String key)`, `static bool isAfter(String a, String b)`
  - `MoneyParser`: `static int? tryParseToCents(String raw)` (returns non-negative `int` cents or `null` on invalid/negative/>2 decimals), `static String formatCents(int cents, {bool showSymbol = true, bool showPlusSign = false})`
  - `AssetCategory` enum: `liquid`, `investment`, `liability` with `storageValue`, `displayName`, `fromStorage(String)`
  - Models: `PortfolioValuation`, `TrendPoint`, `TrendRange` (`days7`, `days30`, `monthly`, `yearly`, `all`), `TrendMetric` (`netWorth`, `totalAsset`, `totalLiability`), `MonthlyCategoryStackPoint`, `AccountDeltaItem`, `MonthlySummary`, `PayCycleReport`, `AdjustmentType` (`salary`, `otherInflow`, `toInvestment`, `fromInvestment`), `GainLossColorScheme` (`greenUpRedDown`, `redUpGreenDown`)

- [ ] **Step 1: Write failing tests for `MoneyParser` (pins Review Focus #1) and `DateKey`**
  In `test/core/utils/money_parser_test.dart`:
  ```dart
  test('parses valid inputs to exact integer cents without float drift', () {
    expect(MoneyParser.tryParseToCents('0'), 0);
    expect(MoneyParser.tryParseToCents('0.1'), 10);
    expect(MoneyParser.tryParseToCents('496.96'), 49696);
    expect(MoneyParser.tryParseToCents(' 1,234.50 '), 123450);
    expect(MoneyParser.tryParseToCents('999999999.99'), 99999999999);
  });

  test('rejects invalid, negative, or >2 decimal inputs', () {
    expect(MoneyParser.tryParseToCents(''), isNull);
    expect(MoneyParser.tryParseToCents('-50'), isNull);
    expect(MoneyParser.tryParseToCents('12.345'), isNull);
    expect(MoneyParser.tryParseToCents('abc'), isNull);
    expect(MoneyParser.tryParseToCents('12..3'), isNull);
  });

  test('formats cents with thousands separator and optional sign', () {
    expect(MoneyParser.formatCents(4268050), '¥42,680.50');
    expect(MoneyParser.formatCents(-200000), '-¥2,000.00');
    expect(MoneyParser.formatCents(184020, showPlusSign: true), '+¥1,840.20');
  });
  ```
  In `test/core/utils/date_key_test.dart`: test `monthEnd(2026, 2) == '2026-02-28'`, `monthEnd(2028, 2) == '2028-02-29'`, `shiftWeekendToFriday('2026-12-12') == '2026-12-11'` (Sat -> Fri), `shiftWeekendToFriday('2026-12-13') == '2026-12-11'` (Sun -> Fri), `shiftWeekendToFriday('2026-12-10') == '2026-12-10'` (Thu unchanged), and month-boundary crossing `shiftWeekendToFriday('2027-05-01') == '2027-04-30'`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/core/utils/`
  Expected: FAIL (files not found).

- [ ] **Step 3: Implement `DateKey`, `MoneyParser`, `AssetCategory`, and `valuation_models.dart`**
  - Implement string-splitting decimal parsing in `MoneyParser.tryParseToCents` (strip commas/spaces, split on `.`, validate digits, compute `yuan * 100 + fen` purely in integer math).
  - Implement `DateKey` using local `DateTime(y, m, d)` (never UTC `toIso8601String()` truncation that causes timezone off-by-one bugs).
  - Define immutable domain classes in `asset_category.dart` and `valuation_models.dart` (`debtRatio` returns `double?` where `null` represents `totalAsset == 0 && totalLiability > 0`, rendered as `>100%`).

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/core/utils/`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/core/utils lib/domain/models test/core/utils
  git commit -m "feat: add integer-cent MoneyParser, DateKey utilities, and domain models"
  ```

---

### Task 3: Local SQLite Schema (Drift) & Core Repositories

**Files:**
- Create: `lib/data/db/app_database.dart`
- Create: `lib/data/repositories/account_repository.dart`
- Create: `lib/data/repositories/snapshot_repository.dart`
- Create: `lib/data/repositories/pay_cycle_repository.dart`
- Create: `lib/data/repositories/settings_repository.dart`
- Test: `test/data/repositories/account_and_snapshot_repository_test.dart`
- Test: `test/data/repositories/pay_cycle_and_settings_repository_test.dart`

**Interfaces:**
- Consumes: `DateKey`, `AssetCategory`, `AdjustmentType`, `GainLossColorScheme` (Task 2)
- Produces:
  - `AppDatabase(QueryExecutor e)` + `AppDatabase.defaults()` (`schemaVersion => 1`) with 6 tables:
    1. `accounts` (`id`, `name`, `category`, `iconKey`, `accentColor`, `sortOrder`, `isArchived`, `archivedAt`, `createdAt`)
    2. `balance_snapshots` (`accountId`, `recordDate`, `balanceCents`, `updatedAt`; composite PK `{accountId, recordDate}`)
    3. `balance_edit_logs` (`id`, `accountId`, `recordDate`, `previousCents`, `newCents`, `editedAt`, `note`)
    4. `pay_cycles` (`cycleKey` PK, `startDate`, `endDate`, `isManualOverride`)
    5. `cycle_adjustments` (`id`, `cycleKey` FK -> `pay_cycles`, `type`, `amountCents`, `label`, `createdAt`)
    6. `app_settings` (`key` PK, `value`)
  - `AccountRepository`:
    - `Stream<List<AccountRow>> watchActiveAccounts()`
    - `Stream<List<AccountRow>> watchArchivedAccounts()`
    - `Future<List<AccountRow>> getAllAccounts()`
    - `Future<String> createAccount({required String name, required AssetCategory category, required String iconKey, required int accentColor, int initialBalanceCents = 0, String? initialDateKey})`
    - `Future<void> updateAccount({required String id, required String name, required AssetCategory category, required String iconKey, required int accentColor})`
    - `Future<void> reorderAccounts(List<String> orderedIds)`
    - `Future<void> archiveAccountWithZero(String id, {required String archiveDateKey})` (atomically writes `0` snapshot + edit log if current balance != 0, sets `isArchived = true`, `archivedAt = archiveDateKey`)
    - `Future<void> restoreAccount(String id)`
    - `Future<void> hardDeleteAccount(String id)` (deletes snapshots, logs, and account atomically)
  - `SnapshotRepository`:
    - `Future<void> upsertDailyBalance({required String accountId, required String recordDate, required int balanceCents, String? note, DateTime? now})` (rejects future `recordDate > today`; overwrites `(accountId, recordDate)` and appends `balance_edit_logs`)
    - `Stream<List<BalanceSnapshotRow>> watchAllSnapshots()`
    - `Future<List<BalanceSnapshotRow>> getAllSnapshots()`
    - `Stream<List<BalanceEditLogRow>> watchEditLogs(String accountId, {int limit = 30})`
  - `PayCycleRepository`:
    - `Future<PaydayConfig> getConfig()`, `Stream<PaydayConfig> watchConfig()`, `Future<void> saveConfig(PaydayConfig config)`
    - `Future<List<PayCycleRow>> getAllCycles()`, `Stream<List<PayCycleRow>> watchAllCycles()`, `Future<void> upsertCycle(PayCycleRow cycle)`
    - `Future<void> overrideCycleStartDate({required String cycleKey, required String newStartDate})` (updates target `startDate`, sets `isManualOverride = true`, stitches previous cycle `endDate = DateKey.addDays(newStartDate, -1)`)
    - `Stream<List<CycleAdjustmentRow>> watchAdjustments(String cycleKey)`, `Future<List<CycleAdjustmentRow>> getAllAdjustments()`, `Future<String> addAdjustment(...)`, `Future<void> deleteAdjustment(String id)`
  - `SettingsRepository`:
    - `Stream<AppPreferences> watchPreferences()`, `Future<AppPreferences> getPreferences()`, `Future<void> updatePreferences(AppPreferences prefs)` (stores `themeMode`, `gainLossScheme`, `hideAmountsOnLaunch`, `biometricLockEnabled`).

- [ ] **Step 1: Write failing repository tests on `NativeDatabase.memory()` (pins Review Focus #3)**
  In `test/data/repositories/account_and_snapshot_repository_test.dart`:
  - `same-day multiple edits collapse to single snapshot while preserving two edit log rows` (edit CMB twice on `2026-12-12` -> 1 row in `balance_snapshots` with final value, 2 rows in `balance_edit_logs`).
  - `backfilling past date does not overwrite later snapshot` (save `2026-12-10` = 10000, backfill `2026-12-05` = 5000 -> both rows exist independently).
  - `rejects future recordDate with ArgumentError`.
  - `archiveAccountWithZero writes zero snapshot on archiveDate and hides from active stream; restoreAccount unhides while keeping historical zero`.
  - `hardDeleteAccount removes account, snapshots, and edit logs`.
  In `test/data/repositories/pay_cycle_and_settings_repository_test.dart`:
  - Test `overrideCycleStartDate` stitches previous cycle `endDate` to `newStartDate - 1 day`.
  - Test `SettingsRepository` persists `themeMode`, `gainLossScheme`, `hideAmountsOnLaunch`, `biometricLockEnabled`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/data/repositories/`
  Expected: FAIL (files not found).

- [ ] **Step 3: Implement `AppDatabase`, run Drift codegen, and implement the 4 repositories**
  - Define tables in `lib/data/db/app_database.dart` annotated with `@DataClassName('AccountRow')`, `@DataClassName('BalanceSnapshotRow')`, `@DataClassName('BalanceEditLogRow')`, `@DataClassName('PayCycleRow')`, `@DataClassName('CycleAdjustmentRow')`, `@DataClassName('AppSettingRow')`, and enable `PRAGMA foreign_keys = ON` in `MigrationStrategy.beforeOpen`.
  - Run: `dart run build_runner build --delete-conflicting-outputs` to generate `app_database.g.dart`.
  - Implement `AccountRepository`, `SnapshotRepository`, `PayCycleRepository`, `SettingsRepository` with transactions for multi-table operations.

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/data/repositories/`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/data/db lib/data/repositories test/data/repositories
  git commit -m "feat: implement Drift SQLite schema and local repositories"
  ```

---

### Task 4: Valuation Engine & Monthly Summary Service

**Files:**
- Create: `lib/domain/services/valuation_engine.dart`
- Create: `lib/domain/services/monthly_summary_service.dart`
- Test: `test/domain/services/valuation_engine_test.dart`
- Test: `test/domain/services/monthly_summary_service_test.dart`

**Interfaces:**
- Consumes: `DateKey`, `AssetCategory`, `ValuationModels` (Task 2), `AccountRow` / `BalanceSnapshotRow` (Task 3)
- Produces:
  - `ValuationEngine`:
    - `int effectiveBalanceOn(String accountId, String dateKey, List<BalanceSnapshotRow> snapshots)` (carry-forward latest `recordDate <= dateKey`, else `0`)
    - `PortfolioValuation evaluateOn(String dateKey, List<AccountRow> accounts, List<BalanceSnapshotRow> snapshots)`
    - `String? earliestSnapshotDate(List<BalanceSnapshotRow> snapshots)`
    - `List<TrendPoint> buildTrendSeries({required TrendMetric metric, required TrendRange range, required String todayKey, required List<AccountRow> accounts, required List<BalanceSnapshotRow> snapshots})`
    - `List<MonthlyCategoryStackPoint> buildMonthlyCategoryEvolution({required String todayKey, required int maxMonths, required List<AccountRow> accounts, required List<BalanceSnapshotRow> snapshots})`
    - `List<AccountBalanceRankItem> buildAccountRanking({required String dateKey, required TrendMetric scope, required List<AccountRow> accounts, required List<BalanceSnapshotRow> snapshots})` (for `totalLiability` ranks liabilities; otherwise ranks active asset accounts descending)
  - `MonthlySummaryService`:
    - `MonthlySummary buildSummary({required int year, required int month, required String todayKey, required List<AccountRow> accounts, required List<BalanceSnapshotRow> snapshots})`

- [ ] **Step 1: Write failing unit tests (pins Review Focus #2 and #3)**
  In `test/domain/services/valuation_engine_test.dart`:
  - `carry-forward computes unchanged accounts from latest prior date and handles intraday transfer collapse`.
  - `backfill on Dec 5 changes Dec 5..Dec 9 totals without altering Dec 10`.
  - `zero assets with 200000 liability yields netWorth -200000 and debtRatio null (>100% sentinel) without division error`.
  - `single-day new user produces 1 point on earliestSnapshotDate with zero leading fake zero days`.
  - `buildMonthlyCategoryEvolution aggregates WeChat, Alipay, and CMB into liquid while keeping fund/stock in investment`.
  - `sampling rules: days7/days30 daily, monthly takes month-end (today for current month), yearly takes year-end, all adapts (>90d weekly, >365d monthly) and preserves first & latest points`.
  In `test/domain/services/monthly_summary_service_test.dart`:
  - `computes month net change vs previous month-end, peak/trough with exact dates, debt ratio delta, and account delta ranking sorted by absolute change`.
  - `first-ever month falls back baseline from previous month-end to earliest snapshot date in that month`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/domain/services/valuation_engine_test.dart test/domain/services/monthly_summary_service_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `ValuationEngine` and `MonthlySummaryService`**
  - Pre-index snapshots by `accountId` sorted ascending by `recordDate` and use binary search for $O(\log N)$ carry-forward lookups so multi-year daily scans run in <5ms.
  - Keep all calculations strictly pure and deterministic (accept `todayKey` as explicit parameter, never call `DateTime.now()` inside domain services).

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/domain/services/valuation_engine_test.dart test/domain/services/monthly_summary_service_test.dart`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/domain/services/valuation_engine.dart lib/domain/services/monthly_summary_service.dart test/domain/services/
  git commit -m "feat: add carry-forward ValuationEngine and MonthlySummaryService"
  ```

---

### Task 5: Payday Cycle & Real Expense Estimator Service

**Files:**
- Create: `lib/domain/services/payday_expense_service.dart`
- Test: `test/domain/services/payday_expense_service_test.dart`

**Interfaces:**
- Consumes: `DateKey`, `PayCycleReport`, `AdjustmentType` (Task 2), `PaydayConfig`, `PayCycleRow`, `CycleAdjustmentRow` (Task 3), `ValuationEngine` (Task 4)
- Produces:
  - `PaydayExpenseService`:
    - `String computeScheduledStartDate({required int year, required int month, required PaydayConfig config})` (`paydayRule` `1..28` or `last_day`, applying `shiftWeekendToFriday` when enabled)
    - `Future<PayCycleRow> ensureCycleExists({required String cycleKey, required PaydayConfig config, required PayCycleRepository repo})` (reads persisted cycle if frozen; otherwise generates `startDate` and `endDate` = next cycle's `startDate - 1 day`, persisting it)
    - `PayCycleReport evaluateCycle({required PayCycleRow cycle, required String todayKey, required List<AccountRow> accounts, required List<BalanceSnapshotRow> snapshots, required List<CycleAdjustmentRow> adjustments})`
    - `List<PayCycleReport> evaluateRecentCycles({required List<PayCycleRow> cycles, required String todayKey, ...})` (up to 6 recent cycles for comparison bar chart)

- [ ] **Step 1: Write failing tests (pins Review Focus #4)**
  In `test/domain/services/payday_expense_service_test.dart`:
  - `standard payday math: Dec 9 liquidNet=1000000, Dec 10 salary=800000 (confirmed), Jan 9 liquidNet=1400000 -> estimatedSpending=400000, savingsRate=0.5`.
  - `excludes investment account gains/losses from estimatedSpending`.
  - `credit card closed loop: spending 200000 on credit card increases estimatedSpending by 200000; paying off card from debit card next week adds 0`.
  - `transfer_to_investment adjustment prevents bank-to-fund transfer from inflating estimatedSpending`.
  - `negative estimatedSpending sets hasNegativeSpendingWarning = true without crashing`.
  - `weekend shift: paydayRule=10 on Sat shifts to Fri; paydayRule=last_day handles leap year Feb 2028 (29th) & non-leap Feb 2026 (28th Sat -> 27th Fri); paydayRule=1 on Sun crosses month boundary cleanly and adjacent cycle endDate stitches to startDate - 1d`.
  - `changing global paydayRule freezes existing persisted historical cycles`.
  - `first-ever cycle with no snapshot before cycle.startDate falls back StartRefDate to earliest snapshot within cycle and sets isFirstCycleFallback = true`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/domain/services/payday_expense_service_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `PaydayExpenseService`**
  - Implement formula from Spec Section 5.4 verbatim:
    `netExternalInflow = salary + otherInflow + fromInvestment - toInvestment`
    `liquidNetDelta = liquidNetWorth(endRefDate) - liquidNetWorth(startRefDate)`
    `estimatedSpending = netExternalInflow - liquidNetDelta`
  - Compute `dailyAverageCents` over elapsed days (`max(1, daysBetween(startRefDate, endRefDate))`) and `savingsRate` (`netExternalInflow > 0 ? (netExternalInflow - estimatedSpending) / netExternalInflow : null`).

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/domain/services/payday_expense_service_test.dart`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/domain/services/payday_expense_service.dart test/domain/services/payday_expense_service_test.dart
  git commit -m "feat: add PaydayExpenseService with weekend-shift cycles and liquid-net spending math"
  ```

---

### Task 6: Lossless JSON Backup/Restore & Daily CSV Export

**Files:**
- Create: `lib/data/repositories/backup_repository.dart`
- Test: `test/data/repositories/backup_repository_test.dart`

**Interfaces:**
- Consumes: `AppDatabase` (Task 3), `ValuationEngine` (Task 4), `MoneyParser` (Task 2)
- Produces:
  - `BackupRepository`:
    - `static const int currentSchemaVersion = 1;`
    - `Future<String> exportJson({DateTime? exportedAt})` (serializes `schemaVersion`, `exportedAt`, `accounts`, `balanceSnapshots`, `balanceEditLogs`, `payCycles`, `cycleAdjustments`, `appSettings`)
    - `Future<BackupSummary> validateJson(String rawJson)` (throws `BackupValidationException` with human-readable message on malformed JSON, unsupported `schemaVersion`, invalid `category`/`type`, negative cents, or broken FK)
    - `Future<void> restoreFromJson(String rawJson)` (validates first, then replaces all 6 tables inside a single `db.transaction(...)`)
    - `Future<String> exportDailyCsv({required String todayKey})` (UTF-8 with BOM `\uFEFF`, header `日期,总资产,流动资金,投资理财,总负债,净资产,<各账户名...>`, one row per calendar day from earliest snapshot to `todayKey`)

- [ ] **Step 1: Write failing tests (pins Review Focus #5)**
  In `test/data/repositories/backup_repository_test.dart`:
  - `round-trip JSON export -> wipe DB -> restore reproduces all 6 tables identically (accounts, snapshots, logs, pay_cycles, adjustments, settings including gainLossScheme)`.
  - `corrupt JSON, unsupported schemaVersion=99, invalid category, or orphan snapshot accountId throws BackupValidationException and leaves existing DB 100% untouched`.
  - `exportDailyCsv produces UTF-8 BOM header and exact carry-forward daily yuan rows`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/data/repositories/backup_repository_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `BackupRepository`**
  - Validate complete payload in memory before starting the Drift transaction; inside the transaction clear child tables first (`cycle_adjustments`, `balance_edit_logs`, `balance_snapshots`, `pay_cycles`, `accounts`, `app_settings`) then batch-insert restored rows.

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/data/repositories/backup_repository_test.dart`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/data/repositories/backup_repository.dart test/data/repositories/backup_repository_test.dart
  git commit -m "feat: add validated JSON backup/restore and UTF-8 CSV export"
  ```

---

### Task 7: Design System, Dual Themes, Frosted Glass & Built-in Brand SVG Assets

**Files:**
- Create: `lib/core/theme/app_colors.dart`
- Create: `lib/core/theme/semantic_colors.dart`
- Create: `lib/core/theme/app_theme.dart`
- Create: `lib/core/widgets/frosted_container.dart`
- Create: `lib/core/widgets/amount_text.dart`
- Create: `lib/core/widgets/account_icon.dart`
- Create: `assets/icons/brands/*.svg` (bundled crisp vector icons for: `wechat`, `alipay`, `icbc`, `ccb`, `abc`, `boc`, `cmb`, `bocom`, `psbc`, `pingan`, `citic`, `spdb`, `cib`, `cmbc`, `ceb`, `hxb`, `cgb`, `mybank`, `webank`, plus generic `cash`, `bank_card`, `credit_card`, `fund`, `stock`, `wealth`, `debt`)
- Test: `test/core/widgets/theme_and_widgets_test.dart`

**Interfaces:**
- Consumes: `MoneyParser`, `AssetCategory`, `GainLossColorScheme` (Task 2)
- Produces:
  - `AppTheme.light(GainLossColorScheme scheme)` & `AppTheme.dark(GainLossColorScheme scheme)`
  - `SemanticColors extends ThemeExtension<SemanticColors>` (`positive`, `negative`, `liquid`, `investment`, `liability`, `cardBackground`, `cardBorder`, `frostedFill`, `frostedBorder`)
  - `FrostedContainer({required Widget child, BorderRadius borderRadius, double sigma = 18, EdgeInsets? padding})`
  - `AmountText(int cents, {required bool masked, TextStyle? style, bool showSymbol = true, bool showPlusSign = false})` (always applies `FontFeature.tabularFigures()`, renders `'••••••'` when `masked == true`)
  - `AccountIconRegistry.presets` (categorized icon list with label, `iconKey`, `assetPath`, `defaultAccentColor`) and `AccountIcon({required String iconKey, required String fallbackName, required int accentColor, double size = 36})`

- [ ] **Step 1: Write failing widget tests**
  In `test/core/widgets/theme_and_widgets_test.dart`:
  - `AppTheme.light` uses `#F3F5F8` scaffold and `#FFFFFF` card; `AppTheme.dark` uses `#0B0E14` scaffold and `#151A23` card.
  - `SemanticColors` swaps `positive` / `negative` between `greenUpRedDown` (`#10B981`/`#EF4444`) and `redUpGreenDown` (`#EF4444`/`#10B981`).
  - `AmountText` renders `'¥42,680.50'` when unmasked and `'••••••'` when masked, with `FontFeature.tabularFigures()` set.
  - `AccountIcon` renders bundled SVG for known `iconKey` (e.g., `'cmb'`, `'wechat'`, `'alipay'`) and gracefully falls back to first-character monogram badge for unknown `iconKey`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/core/widgets/theme_and_widgets_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Create brand/generic SVG assets and implement theme & core widgets**
  - Create clean, uniform-viewBox (`0 0 48 48`) SVG vector assets under `assets/icons/brands/`.
  - Wrap SVG inside a crisp rounded container (`BorderRadius.circular(10)`) with subtle light-tinted plate in Dark Mode so dark-stroke brand logos stay legible.
  - Implement `FrostedContainer` with `ClipRRect` + `BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma))` + 1px hairline border.

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/core/widgets/theme_and_widgets_test.dart`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add assets/icons/brands lib/core/theme lib/core/widgets test/core/widgets
  git commit -m "feat: add dual Light/Dark theme system, frosted glass, and brand SVG icon set"
  ```

---

### Task 8: App Navigation Shell & Assets Home Feature

**Files:**
- Create: `lib/app/navigation_shell.dart`
- Create: `lib/features/assets/assets_providers.dart`
- Create: `lib/features/assets/assets_home_screen.dart`
- Create: `lib/features/assets/balance_edit_sheet.dart`
- Create: `lib/features/assets/account_form_screen.dart`
- Test: `test/features/assets/assets_home_and_sheet_test.dart`

**Interfaces:**
- Consumes: Repositories (Task 3), `ValuationEngine` (Task 4), Theme/Widgets (Task 7)
- Produces:
  - `databaseProvider`, `accountRepositoryProvider`, `snapshotRepositoryProvider`, `amountMaskedProvider`, `activeAccountsWithBalancesProvider`, `currentPortfolioValuationProvider`
  - `NavigationShell` (3-tab floating frosted-glass capsule bottom bar: `资产`, `图表`, `我的`)
  - `AssetsHomeScreen`: Hero Net Worth card (Net Worth + eye toggle + Total Asset / Total Liability; **NO green monthly delta pill**), grouped cards for `流动资金`, `投资理财`, `负债` with subtotals, `+` button to `AccountFormScreen`.
  - `BalanceEditSheet`: Frosted modal sheet with auto-focused balance input, date chip (defaults to `今天`, date picker capped at `Today`), optional 1-line note, `保存` button, concise recent edit log list (NO per-account trend chart), top-right `编辑账户` button.
  - `AccountFormScreen`: Name, macro category selector (shows recalculation warning dialog when changing category on existing account), brand SVG icon picker, create/save, and for existing accounts: `归档账户` (`清零并归档` / `取消` when balance > 0) and `永久删除` (destructive warning dialog).

- [ ] **Step 1: Write failing widget tests**
  In `test/features/assets/assets_home_and_sheet_test.dart`:
  - `AssetsHomeScreen renders Net Worth, Total Asset, Total Liability, grouped macro categories, and does NOT render any monthly delta pill under Net Worth`.
  - `Tapping eye icon toggles all home amounts to ••••••`.
  - `Tapping an account opens BalanceEditSheet without a trend chart, saving a new amount updates Home totals immediately and appends to recent edit logs`.
  - `Archiving a non-zero account shows only "清零并归档" and "取消"; confirming zeroes balance and removes account from Home`.
  - `Changing category on an existing account displays recalculation warning dialog before saving`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/features/assets/assets_home_and_sheet_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `NavigationShell`, `assets_providers.dart`, `AssetsHomeScreen`, `BalanceEditSheet`, and `AccountFormScreen`**
  - Keep bottom list padding generous (`112px`) so the floating frosted-glass bottom pill never obscures the last account row.
  - Pre-fill numeric input cleanly and validate via `MoneyParser.tryParseToCents`.

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/features/assets/assets_home_and_sheet_test.dart`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/app/navigation_shell.dart lib/features/assets test/features/assets
  git commit -m "feat: implement 3-tab frosted shell, Assets Home, BalanceEditSheet, and AccountForm"
  ```

---

### Task 9: Analytics Center (Trends & Structure, Monthly Summary, Payday Expense Estimator)

**Files:**
- Create: `lib/features/analytics/analytics_providers.dart`
- Create: `lib/features/analytics/analytics_screen.dart`
- Create: `lib/features/analytics/widgets/trend_structure_tab.dart`
- Create: `lib/features/analytics/widgets/monthly_summary_tab.dart`
- Create: `lib/features/analytics/widgets/payday_expense_tab.dart`
- Test: `test/features/analytics/analytics_screen_test.dart`

**Interfaces:**
- Consumes: `ValuationEngine`, `MonthlySummaryService` (Task 4), `PaydayExpenseService` (Task 5), `AssetsProviders` (Task 8), `SemanticColors` & `FrostedContainer` (Task 7)
- Produces:
  - `AnalyticsScreen` with top iOS `CupertinoSlidingSegmentedControl` switching `走势与结构` | `月度总结` | `消费推算`.
  - `TrendStructureTab`:
    - Metric switcher (`净资产` | `总资产` | `负债`) & range chips (`近7天` | `近30天` | `按月` | `按年` | `全部`).
    - Smooth `fl_chart` `LineChart` with touch scrubbing vertical hairline + frosted floating tooltip (date, exact amount, delta vs prior point).
    - Macro structure `PieChart` donut (`流动资金` vs `投资理财`, or liability accounts when metric is `负债`).
    - Monthly stacked `BarChart` (`流动资金` + `投资理财` over recent 6–12 months).
    - Individual account ranking card with percentage and subtle tinted progress bars.
  - `MonthlySummaryTab`:
    - `< YYYY年MM月 >` month navigator, hero summary card (month-end net worth, month net change `¥` & `%`, peak/trough with dates, debt ratio & delta), and Account Delta Ranking card using `SemanticColors`.
  - `PaydayExpenseTab`:
    - Unconfigured onboarding card (pick payday `1..28` or `月末最后一天`, weekend-to-Friday toggle default ON, optional default salary).
    - Configured view: cycle selector `< MM.DD – MM.DD ✎ >` (tapping date opens single-cycle `start_date` override picker), real spending hero card + daily average + savings rate + transparent formula breakdown (`已确认收入 − 流动净资产净增 = 推算支出`), gentle negative-spending banner when triggered, 1-tap `一键确认本月工资 ¥X` button + `+ 补充记录` sheet (salary / other inflow / transfer to or from investment), and 6-cycle comparison `BarChart`.

- [ ] **Step 1: Write failing widget tests (pins Review Focus #2 UI safety)**
  In `test/features/analytics/analytics_screen_test.dart`:
  - `AnalyticsScreen switches cleanly across 走势与结构, 月度总结, and 消费推算`.
  - `TrendStructureTab handles empty state, single-day user state, and negative net worth without layout/chart exceptions`.
  - `MonthlySummaryTab displays net change, peak/trough dates, and account delta ranking respecting SemanticColors`.
  - `PaydayExpenseTab shows onboarding when unconfigured; after saving payday config, displays cycle breakdown, 1-tap salary confirm button, and updates spending immediately when salary is confirmed`.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/features/analytics/analytics_screen_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `analytics_providers.dart`, `AnalyticsScreen`, and the 3 tab widgets**
  - Respect `amountMaskedProvider` across all numeric labels and chart tooltips (`••••••` when masked).
  - Guard `fl_chart` minY/maxY bounds when all points have equal values (add symmetric padding so flat lines center cleanly instead of crashing with `minY == maxY`).

- [ ] **Step 4: Run tests to verify pass**
  Run: `flutter test test/features/analytics/analytics_screen_test.dart`
  Expected: All tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/features/analytics test/features/analytics
  git commit -m "feat: implement Analytics center with interactive charts, monthly summary, and payday estimator"
  ```

---

### Task 10: Settings, Archived Accounts, Privacy Lock, Root Wiring & End-to-End Verification

**Files:**
- Create: `lib/features/settings/settings_providers.dart`
- Create: `lib/features/settings/settings_screen.dart`
- Create: `lib/features/settings/archived_accounts_screen.dart`
- Create: `lib/features/settings/privacy_lock_gate.dart`
- Create: `lib/app/app.dart`
- Modify: `lib/main.dart`
- Test: `test/features/settings/settings_and_lock_test.dart`
- Test: `test/integration/end_to_end_journey_test.dart`

**Interfaces:**
- Consumes: `SettingsRepository`, `BackupRepository`, `AccountRepository`, `PayCycleRepository` (Tasks 3, 6), `NavigationShell` (Task 8), `AssetsHomeScreen` (Task 8), `AnalyticsScreen` (Task 9)
- Produces:
  - `ClearAssetApp` (`lib/app/app.dart`) wiring `AppTheme.light/dark`, `ThemeMode`, `SemanticColors`, `PrivacyLockGate`, and `NavigationShell`.
  - `SettingsScreen`: Theme mode selector (`跟随系统`/`浅色`/`深色`), Gain/Loss color toggle (`绿涨红跌`/`红涨绿跌`), Biometric lock toggle, Hide-on-launch toggle, Archived accounts entry, Payday settings editor, JSON backup export (`share_plus` `SharePlus.instance.share(ShareParams(...))`), JSON restore (`file_picker` + validate + confirm dialog), CSV export, Open-source & trademark notice sheet.
  - `ArchivedAccountsScreen`: Lists archived accounts with restore, view edit log, and permanent delete (with confirmation).
  - `PrivacyLockGate`: Injectable `BiometricAuthenticator` interface wrapping `local_auth` v3 (`authenticate(..., options: AuthenticationOptions(stickyAuth: true))`) for testability; shows frosted privacy curtain whenever app enters `AppLifecycleState.inactive` / `paused` if lock is enabled.

- [ ] **Step 1: Write failing settings, privacy-lock, and E2E journey tests**
  In `test/features/settings/settings_and_lock_test.dart`:
  - `Toggling ThemeMode and GainLossColorScheme updates AppTheme and persists to SettingsRepository`.
  - `PrivacyLockGate blocks UI when enabled until injected authenticator returns true, and shows privacy overlay on lifecycle pause`.
  - `ArchivedAccountsScreen restores an archived account back to active list`.
  In `test/integration/end_to_end_journey_test.dart`:
  - Full journey on in-memory DB pumping `ClearAssetApp`: create CMB (`liquid`), WeChat (`liquid`), Fund (`investment`), Credit Card (`liability`) -> perform same-day intraday transfer updates -> backfill historical day -> verify Analytics Trends & Monthly Summary -> configure Payday & confirm salary -> verify real spending calculation -> export JSON -> wipe DB -> restore JSON -> verify UI shows exact original Net Worth.

- [ ] **Step 2: Run tests to verify failure**
  Run: `flutter test test/features/settings/ test/integration/`
  Expected: FAIL.

- [ ] **Step 3: Implement `SettingsScreen`, `ArchivedAccountsScreen`, `PrivacyLockGate`, `ClearAssetApp`, and wire `lib/main.dart`**
  - Use `WidgetsBindingObserver` in `PrivacyLockGate` to immediately cover sensitive numbers with a frosted overlay when backgrounded.
  - Initialize `hideAmountsOnLaunch` into `amountMaskedProvider` at startup.

- [ ] **Step 4: Run full analyzer & test suite**
  Run: `flutter analyze; flutter test`
  Expected: `No issues found!` and 100% of unit, widget, and end-to-end integration tests PASS.

- [ ] **Step 5: Commit**
  ```powershell
  git add lib/app lib/main.dart lib/features/settings test/features/settings test/integration
  git commit -m "feat: wire Settings, PrivacyLockGate, ArchivedAccounts, and end-to-end app root"
  ```
