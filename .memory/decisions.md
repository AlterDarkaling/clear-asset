# Architectural Decisions (`.memory/decisions.md`)

1. **Daily Snapshot Model Over Transaction Ledger (v1.0)**:
   - Balances are tracked as end-of-day snapshots `(accountId, recordDate)` in SQLite (`balance_snapshots`), with every edit appended to `balance_edit_logs`. Multiple intraday edits collapse to one daily state, preventing intraday transfer ("左手倒右手") dips.
2. **Fixed 3 Macro Categories (v1.0)**:
   - Every account belongs to `liquid` (流动资金), `investment` (投资理财), or `liability` (负债, stored non-negative and subtracted in net worth). Categories remain flat in the database; sub-platform granularity is UX-only.
3. **Pure Integer-Cent Math (`int`) (v1.0)**:
   - All money parsing, valuation, monthly summary deltas, payday expense estimation, and Mode B anchor back-calculation operate exclusively in integer cents (`MoneyParser`) with zero `double` math.
4. **100% Local-First Offline & Zero-Permission SAF File Access (v1.0 -> v1.1)**:
   - Release `AndroidManifest.xml` omits `INTERNET` and disables cloud `allowBackup`. Storage access uses SAF / iOS Files (`FileType.any` on pick to bypass ColorOS MIME filtering, plus dual `FilePicker.saveFile` / `SharePlus` export), rejecting `MANAGE_EXTERNAL_STORAGE`.
5. **Qianji-Style 2-Step Category Picker & Authentic Vector Icons (v1.1)**:
   - Top-level grid (`AccountCategoryPickerScreen`) groups 49 presets cleanly by the 3 macro categories; 17 individual banks sit behind `银行卡` / `信用卡` sub-sheets. Selecting an icon auto-fills default name and category only while untouched by the user. Brand SVGs come from verified open-source vector repos (`simple-icons`, `cellier/bank-icon-cn`, `datatrans/payment-logos`), never hand-drawn trademark imitations.
6. **CSV / XLSX Import with Homogeneous Collapse & Mode B Only (v1.1)**:
   - Native pure-Dart `.csv` (UTF-8 / BOM / GBK via `charset`) and `.xlsx` (`archive` + `xml`) parsing. Homogeneous balance tables collapse to the last entry per calendar day; WeChat / Alipay / Qianji bills support Mode B (calendar-day net delta + anchor back-calculation) ONLY, explicitly skipping payday-cycle calibration imports.
7. **Fixed Android Release Keystore via GitHub Secrets (v1.1)**:
   - Single fixed PKCS12 keystore (`clearasset`) materialized in CI via Secrets with fork-PR debug fallback so release builds upgrade in place without breaking contributor PRs.
8. **Schema v2 `includeInTotal` Unified Exclusion (v1.2)**:
   - Added `include_in_total` (`bool`, default `true`) to `Accounts` (`schemaVersion = 2` with `onUpgrade`). Accounts marked excluded still render on Home with a compact `不计入` pill, while `ValuationEngine`, `MonthlySummaryService`, and `PaydayExpenseService` uniformly exclude them.
9. **Qianji `平账` Extraction & Continuous Import Timeline (v1.2)**:
   - `TabularImportService._parseQianjiBill` extracts exact post-reconciliation balances from `平账(old ~ new)` remarks into `homogeneousSnapshots` while keeping Mode B back-calculation for regular flow accounts. `BackupRepository.importAccountSnapshots` tracks chronological `previousCents` across existing and imported snapshots with clean source notes (no verbose parenthetical suffixes).
10. **Liability-Aware Analytics, Yearly Summary & Compact Range Bar (v1.2)**:
    - Default `netWorth` analytics surface active liabilities inside structure pie, companion monthly liability rod, and signed account ranking; `TrendRange` uses a single-row 5-segment capsule bar (`7天 | 30天 | 按月 | 按年 | 全部`); tab 1 expands to `总结` supporting `按月` / `按年` (`YearlySummary`) with quick year/month picker.
