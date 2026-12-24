import 'dart:convert';

import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/payday_expense_service.dart';
import 'package:clear_asset/domain/services/valuation_engine.dart';

/// Structured, UUID-free snapshot report optimized for LLM / AI analysis.
final class AiAnalysisReport {
  const AiAnalysisReport({
    required this.exportedAt,
    required this.todayKey,
    required this.earliestDate,
    required this.hasExcludedAccounts,
    required this.paydayConfig,
    required this.includedOverview,
    required this.allAccountsOverview,
    required this.recentComparison,
    required this.accounts,
    required this.monthlyRollups,
    required this.paydayCycles,
    required this.snapshotEvents,
  });

  final String exportedAt;
  final String todayKey;
  final String? earliestDate;
  final bool hasExcludedAccounts;
  final PaydayConfig paydayConfig;
  final PortfolioValuation includedOverview;
  final PortfolioValuation allAccountsOverview;
  final RecentBalanceComparison recentComparison;
  final List<AiAccountEntry> accounts;
  final List<AiMonthlyRollup> monthlyRollups;
  final List<AiPaydayCycleEntry> paydayCycles;
  final List<AiSnapshotEvent> snapshotEvents;

  static const JsonEncoder _prettyJson = JsonEncoder.withIndent('  ');

  /// Renders a compact, LLM-ready Markdown report with explicit methodology and
  /// ready-to-paste analysis prompts.
  String toMarkdown() {
    final buf = StringBuffer()
      ..writeln('# 净界（ClearAsset）个人资产分析报告')
      ..writeln()
      ..writeln('- **导出时间**：`$exportedAt`')
      ..writeln('- **统计截止**：`$todayKey`')
      ..writeln('- **数据跨度**：${earliestDate == null ? '暂无记录' : '`$earliestDate` ~ `$todayKey`'}')
      ..writeln('- **币种与单位**：人民币元（`CNY`，精确到分，两位小数）')
      ..writeln('- **统计节点**：共 ${accounts.length} 个账户、${monthlyRollups.length} 个月度汇总、${snapshotEvents.length} 条真实余额快照（已省略无变动空白日期）')
      ..writeln()
      ..writeln('## 口径说明（请按此规则解读数据）')
      ..writeln('1. **三大固定分类**：`流动资金`（现金/微信/支付宝/储蓄卡）、`投资理财`（基金/股票/黄金/固收/公积金）、`负债`（信用卡/花呗/借呗/白条等）。')
      ..writeln('2. **负债符号**：负债余额以**正数**表示欠款金额；`净资产 = 总资产 - 总负债`。')
      ..writeln('3. **不计入规则**：标记为「不计入」的账户默认不纳入净资产/总资产/负债与月度汇总；下方仅在存在不计入账户时额外附「含不计入全盘」对照。')
      ..writeln('4. **结转规则**：净界按自然日保存余额快照，未更新的日期自动沿用该账户最近一次已知余额（不把左手倒右手算作收支）。')
      ..writeln('5. **消费推算公式**：`推算支出 = (工资 + 其他外部收入 - 转入投资 + 投资赎回) - 流动净资产净增`（用于剔除股票/基金浮亏干扰）。')
      ..writeln()
      ..writeln('## 一、当前资产总览')
      ..writeln()
      ..writeln('| 口径 | 总资产 | 流动资金 | 投资理财 | 总负债 | 净资产 | 负债率 |')
      ..writeln('| :--- | ---: | ---: | ---: | ---: | ---: | ---: |')
      ..writeln(_overviewMarkdownRow('默认（仅计入）', includedOverview));

    if (hasExcludedAccounts) {
      buf.writeln(_overviewMarkdownRow('含不计入全盘', allAccountsOverview));
    }

    if (!recentComparison.isEmpty) {
      buf
        ..writeln()
        ..writeln('### 近期账面变化（仅计入账户净资产）')
        ..writeln();
      final last = recentComparison.sinceLastRecord;
      if (last != null) {
        buf.writeln(
          '- **距上次记账**（`${last.startRefDate}` → `${last.endRefDate}`，${last.elapsedDays} 天）：'
          '总变化 `${_formatYuan(last.deltaCents, showPlusSign: true)}` 元，'
          '日均 `${_formatYuan(last.dailyAverageDeltaCents, showPlusSign: true)}` 元/天',
        );
      }
      final month = recentComparison.sinceMonthStart;
      if (month != null) {
        final label = month.isFirstMonthFallback ? '首月起至今' : '月初至今';
        buf.writeln(
          '- **$label**（`${month.startRefDate}` → `${month.endRefDate}`，${month.elapsedDays} 天）：'
          '总变化 `${_formatYuan(month.deltaCents, showPlusSign: true)}` 元，'
          '日均 `${_formatYuan(month.dailyAverageDeltaCents, showPlusSign: true)}` 元/天',
        );
      }
    }

    buf
      ..writeln()
      ..writeln('## 二、账户清单')
      ..writeln();
    if (accounts.isEmpty) {
      buf.writeln('_暂无账户_');
    } else {
      buf
        ..writeln('| 账户 | 分类 | 计入总资产 | 状态 | 当前余额(元) | 最后更新 |')
        ..writeln('| :--- | :--- | :---: | :---: | ---: | :--- |');
      for (final acc in accounts) {
        buf.writeln(
          '| ${_mdCell(acc.name)} | ${acc.category.displayName} | '
          '${acc.includeInTotal ? '计入' : '不计入'} | '
          '${acc.isArchived ? '已归档' : '使用中'} | '
          '${_formatYuan(acc.balanceCents)} | '
          '${acc.lastRecordedDate ?? '-'} |',
        );
      }
    }

    buf
      ..writeln()
      ..writeln('## 三、月度资产汇总（仅计入账户）')
      ..writeln();
    if (monthlyRollups.isEmpty) {
      buf.writeln('_暂无月度数据_');
    } else {
      buf
        ..writeln('| 月份 | 截止日 | 总资产 | 流动资金 | 投资理财 | 总负债 | 净资产 | 月净变化 | 负债率 |')
        ..writeln('| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |');
      for (final m in monthlyRollups) {
        final note = m.isFirstMonthFallback ? '*' : '';
        buf.writeln(
          '| ${m.month}$note | ${m.endDate} | '
          '${_formatYuan(m.totalAssetCents)} | '
          '${_formatYuan(m.totalLiquidCents)} | '
          '${_formatYuan(m.totalInvestmentCents)} | '
          '${_formatYuan(m.totalLiabilityCents)} | '
          '${_formatYuan(m.netWorthCents)} | '
          '${_formatYuan(m.netChangeCents, showPlusSign: true)} | '
          '${_formatPercent(m.debtRatio)} |',
        );
      }
      if (monthlyRollups.any((m) => m.isFirstMonthFallback)) {
        buf
          ..writeln()
          ..writeln('> `*` 首月无上月末基线，月净变化以该月最早快照日为准。');
      }
    }

    buf
      ..writeln()
      ..writeln('## 四、发薪周期消费推算（仅计入账户）')
      ..writeln();
    if (paydayCycles.isEmpty) {
      buf.writeln(
        paydayConfig.paydayEnabled ? '_暂无可评估的发薪周期_' : '_未启用发薪周期推算_',
      );
    } else {
      buf
        ..writeln('| 周期 | 起止日期 | 工资 | 其他收入 | 转入投资 | 投资赎回 | 净入账 | 流动净增 | 推算支出 | 日均支出 | 储蓄率 | 调整备注 |')
        ..writeln('| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |');
      for (final c in paydayCycles) {
        final rangeLabel = c.isInProgress
            ? '${c.startDate}~${c.endDate}(截至${c.endRefDate})'
            : '${c.startDate}~${c.endDate}';
        final noteParts = <String>[
          if (c.hasNegativeSpendingWarning) '推算支出为负，请核对漏记入账或赎回',
          ...c.adjustments.map((a) {
            final label =
                (a.label == null || a.label!.isEmpty) ? '' : '(${a.label})';
            return '${a.type.displayName}${_formatYuan(a.amountCents)}$label';
          }),
        ];
        final adjSummary = noteParts.isEmpty ? '-' : noteParts.join('；');
        buf.writeln(
          '| ${c.cycleKey} | $rangeLabel | '
          '${_formatYuan(c.totalSalaryCents)} | '
          '${_formatYuan(c.totalOtherInflowCents)} | '
          '${_formatYuan(c.totalToInvestmentCents)} | '
          '${_formatYuan(c.totalFromInvestmentCents)} | '
          '${_formatYuan(c.netExternalInflowCents)} | '
          '${_formatYuan(c.liquidNetDeltaCents, showPlusSign: true)} | '
          '${_formatYuan(c.estimatedSpendingCents)} | '
          '${_formatYuan(c.dailyAverageCents)} | '
          '${_formatPercent(c.savingsRate)} | '
          '${_mdCell(adjSummary)} |',
        );
      }
    }

    buf
      ..writeln()
      ..writeln('## 五、余额变动快照事件（仅真实记录日）')
      ..writeln();
    if (snapshotEvents.isEmpty) {
      buf.writeln('_暂无快照记录_');
    } else {
      buf
        ..writeln('| 日期 | 账户 | 分类 | 前值(元) | 余额(元) | 变化(元) | 备注 |')
        ..writeln('| :--- | :--- | :--- | ---: | ---: | ---: | :--- |');
      for (final e in snapshotEvents) {
        buf.writeln(
          '| ${e.date} | ${_mdCell(e.accountName)} | ${e.category.displayName} | '
          '${e.previousCents == null ? '-' : _formatYuan(e.previousCents!)} | '
          '${_formatYuan(e.balanceCents)} | '
          '${e.deltaCents == null ? '-' : _formatYuan(e.deltaCents!, showPlusSign: true)} | '
          '${_mdCell(e.note ?? '-')} |',
        );
      }
    }

    buf
      ..writeln()
      ..writeln('## 附：可直接复制给 AI 的提问模板')
      ..writeln('1. 请基于以上月度汇总与发薪周期数据，评估我最近 3~6 个月的真实净资产趋势、储蓄率变化与消费波动原因。')
      ..writeln('2. 请检查我的流动资金 / 投资理财 / 负债结构，估算现有流动资金大约能覆盖几个月的日均支出（应急金安全垫）。')
      ..writeln('3. 请结合「余额变动快照事件」找出异常大额变动日期，并提醒我哪些变动可能是转账/浮亏而非真实消费。');

    return buf.toString();
  }

  /// Renders a UUID-free semantic JSON payload suited for Python/code-interpreter
  /// analysis and structured LLM consumption.
  String toJson() {
    final payload = <String, dynamic>{
      'format': 'clearasset-ai-report',
      'formatVersion': 1,
      'exportedAt': exportedAt,
      'asOfDate': todayKey,
      'earliestDate': earliestDate,
      'currency': 'CNY',
      'moneyUnit': 'yuan_string_2dp',
      'percentUnit': 'percent_string_1dp',
      'methodology': <String, dynamic>{
        'categories': <String, String>{
          'liquid': '流动资金（现金、微信、支付宝、储蓄卡等）',
          'investment': '投资理财（基金、股票、黄金、债券、固收、公积金等）',
          'liability': '负债（信用卡、花呗、借呗、白条等，正数表示欠款）',
        },
        'netWorthFormula': 'totalAssets - totalLiability',
        'includeInTotalRule':
            '默认总览与月度汇总仅统计 includeInTotal=true 的账户；若存在不计入账户，额外提供 allAccountsIncludingExcluded 对照。',
        'carryForwardRule':
            '未单独记录快照的日期自动沿用该账户最近一次已知余额，不将账户间转账计为收支。',
        'paydaySpendingFormula':
            '(salary + otherInflow - toInvestment + fromInvestment) - liquidNetDelta',
        'snapshotEventsNote': '仅包含真实有记录的日期节点，已省略无变化空白日期以节省 Token。',
      },
      'overview': <String, dynamic>{
        'includedOnly': _valuationToJson(includedOverview),
        if (hasExcludedAccounts)
          'allAccountsIncludingExcluded':
              _valuationToJson(allAccountsOverview),
        'recentComparison': <String, dynamic>{
          'sinceLastRecord':
              _comparisonToJson(recentComparison.sinceLastRecord),
          'sinceMonthStart':
              _comparisonToJson(recentComparison.sinceMonthStart),
        },
      },
      'accounts': accounts
          .map(
            (a) => <String, dynamic>{
              'name': a.name,
              'category': a.category.storageValue,
              'categoryLabel': a.category.displayName,
              'includeInTotal': a.includeInTotal,
              'isArchived': a.isArchived,
              'balanceYuan': _formatYuan(a.balanceCents),
              'lastRecordedDate': a.lastRecordedDate,
            },
          )
          .toList(growable: false),
      'monthlyRollups': monthlyRollups
          .map(
            (m) => <String, dynamic>{
              'month': m.month,
              'endDate': m.endDate,
              'isFirstMonthFallback': m.isFirstMonthFallback,
              'totalAssetsYuan': _formatYuan(m.totalAssetCents),
              'liquidYuan': _formatYuan(m.totalLiquidCents),
              'investmentYuan': _formatYuan(m.totalInvestmentCents),
              'liabilityYuan': _formatYuan(m.totalLiabilityCents),
              'netWorthYuan': _formatYuan(m.netWorthCents),
              'netChangeYuan': _formatYuan(m.netChangeCents),
              'debtRatioPercent': _formatPercentValue(m.debtRatio),
            },
          )
          .toList(growable: false),
      'paydayCycles': paydayCycles
          .map(
            (c) => <String, dynamic>{
              'cycleKey': c.cycleKey,
              'startDate': c.startDate,
              'endDate': c.endDate,
              'startRefDate': c.startRefDate,
              'endRefDate': c.endRefDate,
              'isInProgress': c.isInProgress,
              'isManualOverride': c.isManualOverride,
              'isFirstCycleFallback': c.isFirstCycleFallback,
              'hasConfirmedSalary': c.hasConfirmedSalary,
              'hasNegativeSpendingWarning': c.hasNegativeSpendingWarning,
              'salaryYuan': _formatYuan(c.totalSalaryCents),
              'otherInflowYuan': _formatYuan(c.totalOtherInflowCents),
              'toInvestmentYuan': _formatYuan(c.totalToInvestmentCents),
              'fromInvestmentYuan': _formatYuan(c.totalFromInvestmentCents),
              'netExternalInflowYuan': _formatYuan(c.netExternalInflowCents),
              'liquidNetDeltaYuan': _formatYuan(c.liquidNetDeltaCents),
              'estimatedSpendingYuan': _formatYuan(c.estimatedSpendingCents),
              'dailyAverageSpendingYuan': _formatYuan(c.dailyAverageCents),
              'savingsRatePercent': _formatPercentValue(c.savingsRate),
              'adjustments': c.adjustments
                  .map(
                    (adj) => <String, dynamic>{
                      'type': adj.type.storageValue,
                      'typeLabel': adj.type.displayName,
                      'amountYuan': _formatYuan(adj.amountCents),
                      'label': adj.label,
                    },
                  )
                  .toList(growable: false),
            },
          )
          .toList(growable: false),
      'snapshotEvents': snapshotEvents
          .map(
            (e) => <String, dynamic>{
              'date': e.date,
              'account': e.accountName,
              'category': e.category.storageValue,
              'includeInTotal': e.includeInTotal,
              'previousYuan':
                  e.previousCents == null ? null : _formatYuan(e.previousCents!),
              'balanceYuan': _formatYuan(e.balanceCents),
              'deltaYuan':
                  e.deltaCents == null ? null : _formatYuan(e.deltaCents!),
              'note': e.note,
            },
          )
          .toList(growable: false),
    };

    return _prettyJson.convert(payload);
  }

  static String _overviewMarkdownRow(String label, PortfolioValuation val) {
    return '| $label | ${_formatYuan(val.totalAssetCents)} | '
        '${_formatYuan(val.totalLiquidCents)} | '
        '${_formatYuan(val.totalInvestmentCents)} | '
        '${_formatYuan(val.totalLiabilityCents)} | '
        '${_formatYuan(val.netWorthCents)} | '
        '${_formatPercent(val.debtRatio)} |';
  }

  static Map<String, dynamic> _valuationToJson(PortfolioValuation val) {
    return <String, dynamic>{
      'totalAssetsYuan': _formatYuan(val.totalAssetCents),
      'liquidYuan': _formatYuan(val.totalLiquidCents),
      'investmentYuan': _formatYuan(val.totalInvestmentCents),
      'liabilityYuan': _formatYuan(val.totalLiabilityCents),
      'netWorthYuan': _formatYuan(val.netWorthCents),
      'debtRatioPercent': _formatPercentValue(val.debtRatio),
    };
  }

  static Map<String, dynamic>? _comparisonToJson(
    BalanceComparisonPeriod? period,
  ) {
    if (period == null) return null;
    return <String, dynamic>{
      'startRefDate': period.startRefDate,
      'endRefDate': period.endRefDate,
      'elapsedDays': period.elapsedDays,
      'deltaYuan': _formatYuan(period.deltaCents),
      'dailyAverageDeltaYuan': _formatYuan(period.dailyAverageDeltaCents),
      'isFirstMonthFallback': period.isFirstMonthFallback,
    };
  }

  /// Pure integer-cent formatting to `±1234.56` without floating-point math.
  static String _formatYuan(int cents, {bool showPlusSign = false}) {
    final isNegative = cents < 0;
    final absCents = cents.abs();
    final whole = absCents ~/ 100;
    final frac = (absCents % 100).toString().padLeft(2, '0');
    final sign = isNegative ? '-' : (showPlusSign && cents > 0 ? '+' : '');
    return '$sign$whole.$frac';
  }

  static String _formatPercent(double? ratio) {
    if (ratio == null) return '-';
    return '${(ratio * 100).toStringAsFixed(1)}%';
  }

  static String? _formatPercentValue(double? ratio) {
    if (ratio == null) return null;
    return (ratio * 100).toStringAsFixed(1);
  }

  static String _mdCell(String raw) {
    return raw
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('\r', ' ')
        .replaceAll(r'\', r'\\')
        .replaceAll('|', r'\|')
        .trim();
  }
}

final class AiAccountEntry {
  const AiAccountEntry({
    required this.name,
    required this.category,
    required this.includeInTotal,
    required this.isArchived,
    required this.balanceCents,
    required this.lastRecordedDate,
  });

  final String name;
  final AssetCategory category;
  final bool includeInTotal;
  final bool isArchived;
  final int balanceCents;
  final String? lastRecordedDate;
}

final class AiMonthlyRollup {
  const AiMonthlyRollup({
    required this.month,
    required this.endDate,
    required this.isFirstMonthFallback,
    required this.totalAssetCents,
    required this.totalLiquidCents,
    required this.totalInvestmentCents,
    required this.totalLiabilityCents,
    required this.netWorthCents,
    required this.netChangeCents,
    required this.debtRatio,
  });

  final String month;
  final String endDate;
  final bool isFirstMonthFallback;
  final int totalAssetCents;
  final int totalLiquidCents;
  final int totalInvestmentCents;
  final int totalLiabilityCents;
  final int netWorthCents;
  final int netChangeCents;
  final double? debtRatio;
}

final class AiAdjustmentEntry {
  const AiAdjustmentEntry({
    required this.type,
    required this.amountCents,
    required this.label,
  });

  final AdjustmentType type;
  final int amountCents;
  final String? label;
}

final class AiPaydayCycleEntry {
  const AiPaydayCycleEntry({
    required this.cycleKey,
    required this.startDate,
    required this.endDate,
    required this.startRefDate,
    required this.endRefDate,
    required this.isInProgress,
    required this.isManualOverride,
    required this.isFirstCycleFallback,
    required this.hasConfirmedSalary,
    required this.hasNegativeSpendingWarning,
    required this.totalSalaryCents,
    required this.totalOtherInflowCents,
    required this.totalToInvestmentCents,
    required this.totalFromInvestmentCents,
    required this.netExternalInflowCents,
    required this.liquidNetDeltaCents,
    required this.estimatedSpendingCents,
    required this.dailyAverageCents,
    required this.savingsRate,
    required this.adjustments,
  });

  final String cycleKey;
  final String startDate;
  final String endDate;
  final String startRefDate;
  final String endRefDate;
  final bool isInProgress;
  final bool isManualOverride;
  final bool isFirstCycleFallback;
  final bool hasConfirmedSalary;
  final bool hasNegativeSpendingWarning;
  final int totalSalaryCents;
  final int totalOtherInflowCents;
  final int totalToInvestmentCents;
  final int totalFromInvestmentCents;
  final int netExternalInflowCents;
  final int liquidNetDeltaCents;
  final int estimatedSpendingCents;
  final int dailyAverageCents;
  final double? savingsRate;
  final List<AiAdjustmentEntry> adjustments;
}

final class AiSnapshotEvent {
  const AiSnapshotEvent({
    required this.date,
    required this.accountName,
    required this.category,
    required this.includeInTotal,
    required this.previousCents,
    required this.balanceCents,
    required this.deltaCents,
    required this.note,
  });

  final String date;
  final String accountName;
  final AssetCategory category;
  final bool includeInTotal;
  final int? previousCents;
  final int balanceCents;
  final int? deltaCents;
  final String? note;
}

/// Pure, deterministic builder that compiles ClearAsset SQLite tables into an
/// [AiAnalysisReport] reusing existing integer-cent domain engines.
final class AiExportService {
  const AiExportService({
    this.valuationEngine = const ValuationEngine(),
    PaydayExpenseService? paydayExpenseService,
  }) : _paydayService = paydayExpenseService;

  final ValuationEngine valuationEngine;
  final PaydayExpenseService? _paydayService;

  PaydayExpenseService get paydayExpenseService =>
      _paydayService ?? PaydayExpenseService(valuationEngine: valuationEngine);

  AiAnalysisReport buildReport({
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
    required List<BalanceEditLogRow> editLogs,
    required PaydayConfig paydayConfig,
    required List<PayCycleRow> payCycles,
    required List<CycleAdjustmentRow> adjustments,
    required String todayKey,
    DateTime? exportedAt,
  }) {
    DateKey.parse(todayKey);
    final timestamp = DateKey.formatUtcTimestamp(exportedAt ?? DateTime.now());

    // Keep deterministic order (sortOrder, createdAt, id).
    final orderedAccounts = List<AccountRow>.of(accounts)
      ..sort((a, b) {
        final s = a.sortOrder.compareTo(b.sortOrder);
        if (s != 0) return s;
        final c = a.createdAt.compareTo(b.createdAt);
        if (c != 0) return c;
        return a.id.compareTo(b.id);
      });

    final displayNameById = _buildUniqueDisplayNames(orderedAccounts);
    final accountById = <String, AccountRow>{
      for (final a in orderedAccounts) a.id: a,
    };

    // Exclude future snapshots consistently with app valuation rules.
    final eligibleSnapshots = snapshots
        .where((s) => s.recordDate.compareTo(todayKey) <= 0)
        .toList(growable: false);
    final index = valuationEngine.buildIndex(eligibleSnapshots);
    final earliestDate = index.earliestDate;
    final hasExcludedAccounts = orderedAccounts.any((a) => !a.includeInTotal);

    final includedOverview = index.evaluateOn(todayKey, orderedAccounts);
    final allAccountsOverview = index.evaluateOn(
      todayKey,
      orderedAccounts,
      includeExcluded: true,
    );
    final recentComparison = valuationEngine.computeRecentComparison(
      accounts: orderedAccounts,
      snapshots: eligibleSnapshots,
      todayKey: todayKey,
    );

    final lastDateByAccount = <String, String>{};
    for (final s in eligibleSnapshots) {
      final prev = lastDateByAccount[s.accountId];
      if (prev == null || s.recordDate.compareTo(prev) > 0) {
        lastDateByAccount[s.accountId] = s.recordDate;
      }
    }

    final accountEntries = <AiAccountEntry>[
      for (final acc in orderedAccounts)
        AiAccountEntry(
          name: displayNameById[acc.id]!,
          category: AssetCategory.fromStorage(acc.category),
          includeInTotal: acc.includeInTotal,
          isArchived: acc.isArchived,
          balanceCents: index.effectiveBalanceOn(acc.id, todayKey),
          lastRecordedDate: lastDateByAccount[acc.id],
        ),
    ];

    final monthlyRollups = _buildMonthlyRollups(
      earliestDate: earliestDate,
      todayKey: todayKey,
      index: index,
      accounts: orderedAccounts,
    );

    final paydayEntries = _buildPaydayEntries(
      payCycles: payCycles,
      adjustments: adjustments,
      todayKey: todayKey,
      accounts: orderedAccounts,
      snapshots: eligibleSnapshots,
    );

    final snapshotEvents = _buildSnapshotEvents(
      snapshots: eligibleSnapshots,
      editLogs: editLogs,
      accountById: accountById,
      displayNameById: displayNameById,
    );

    return AiAnalysisReport(
      exportedAt: timestamp,
      todayKey: todayKey,
      earliestDate: earliestDate,
      hasExcludedAccounts: hasExcludedAccounts,
      paydayConfig: paydayConfig,
      includedOverview: includedOverview,
      allAccountsOverview: allAccountsOverview,
      recentComparison: recentComparison,
      accounts: accountEntries,
      monthlyRollups: monthlyRollups,
      paydayCycles: paydayEntries,
      snapshotEvents: snapshotEvents,
    );
  }

  static Map<String, String> _buildUniqueDisplayNames(
    List<AccountRow> orderedAccounts,
  ) {
    final counts = <String, int>{};
    for (final a in orderedAccounts) {
      counts[a.name] = (counts[a.name] ?? 0) + 1;
    }
    final usedNames = <String>{};
    final result = <String, String>{};
    for (final a in orderedAccounts) {
      if ((counts[a.name] ?? 0) == 1 && usedNames.add(a.name)) {
        result[a.id] = a.name;
      } else {
        var idx = 1;
        late String candidate;
        do {
          candidate = a.isArchived ? '${a.name}(已归档#$idx)' : '${a.name}(#$idx)';
          idx += 1;
        } while (!usedNames.add(candidate));
        result[a.id] = candidate;
      }
    }
    return result;
  }

  List<AiMonthlyRollup> _buildMonthlyRollups({
    required String? earliestDate,
    required String todayKey,
    required SnapshotIndex index,
    required List<AccountRow> accounts,
  }) {
    if (earliestDate == null) return const [];
    final earliestDt = DateKey.parse(earliestDate);
    final todayDt = DateKey.parse(todayKey);

    final result = <AiMonthlyRollup>[];
    var year = earliestDt.year;
    var month = earliestDt.month;

    while (year < todayDt.year ||
        (year == todayDt.year && month <= todayDt.month)) {
      final monthStart = DateKey.format(DateTime(year, month, 1));
      final monthEnd = DateKey.monthEnd(year, month);
      final endRefDate = monthEnd.compareTo(todayKey) > 0 ? todayKey : monthEnd;
      final prevMonthEnd = DateKey.addDays(monthStart, -1);

      final isFirstMonthFallback = earliestDate.compareTo(prevMonthEnd) > 0;
      final startRefDate = isFirstMonthFallback ? earliestDate : prevMonthEnd;

      final startVal = index.evaluateOn(startRefDate, accounts);
      final endVal = index.evaluateOn(endRefDate, accounts);

      result.add(
        AiMonthlyRollup(
          month: '$year-${month.toString().padLeft(2, '0')}',
          endDate: endRefDate,
          isFirstMonthFallback: isFirstMonthFallback,
          totalAssetCents: endVal.totalAssetCents,
          totalLiquidCents: endVal.totalLiquidCents,
          totalInvestmentCents: endVal.totalInvestmentCents,
          totalLiabilityCents: endVal.totalLiabilityCents,
          netWorthCents: endVal.netWorthCents,
          netChangeCents: endVal.netWorthCents - startVal.netWorthCents,
          debtRatio: endVal.debtRatio,
        ),
      );

      if (month == 12) {
        year += 1;
        month = 1;
      } else {
        month += 1;
      }
    }

    return result;
  }

  List<AiPaydayCycleEntry> _buildPaydayEntries({
    required List<PayCycleRow> payCycles,
    required List<CycleAdjustmentRow> adjustments,
    required String todayKey,
    required List<AccountRow> accounts,
    required List<BalanceSnapshotRow> snapshots,
  }) {
    if (payCycles.isEmpty) return const [];
    final reports = paydayExpenseService.evaluateRecentCycles(
      cycles: payCycles,
      todayKey: todayKey,
      accounts: accounts,
      snapshots: snapshots,
      adjustments: adjustments,
      maxCycles: payCycles.length,
    );
    final adjByCycle = <String, List<CycleAdjustmentRow>>{};
    for (final adj in adjustments) {
      adjByCycle
          .putIfAbsent(adj.cycleKey, () => <CycleAdjustmentRow>[])
          .add(adj);
    }

    return reports.map((r) {
      final cycleAdjs = (adjByCycle[r.cycleKey] ?? const [])
          .map(
            (a) => AiAdjustmentEntry(
              type: AdjustmentType.fromStorage(a.type),
              amountCents: a.amountCents,
              label: a.label,
            ),
          )
          .toList(growable: false);
      return AiPaydayCycleEntry(
        cycleKey: r.cycleKey,
        startDate: r.startDate,
        endDate: r.endDate,
        startRefDate: r.startRefDate,
        endRefDate: r.endRefDate,
        isInProgress: r.endRefDate != r.endDate,
        isManualOverride: r.isManualOverride,
        isFirstCycleFallback: r.isFirstCycleFallback,
        hasConfirmedSalary: r.hasConfirmedSalary,
        hasNegativeSpendingWarning: r.hasNegativeSpendingWarning,
        totalSalaryCents: r.totalSalaryCents,
        totalOtherInflowCents: r.totalOtherInflowCents,
        totalToInvestmentCents: r.totalToInvestmentCents,
        totalFromInvestmentCents: r.totalFromInvestmentCents,
        netExternalInflowCents: r.netExternalInflowCents,
        liquidNetDeltaCents: r.liquidNetDeltaCents,
        estimatedSpendingCents: r.estimatedSpendingCents,
        dailyAverageCents: r.dailyAverageCents,
        savingsRate: r.savingsRate,
        adjustments: cycleAdjs,
      );
    }).toList(growable: false);
  }

  List<AiSnapshotEvent> _buildSnapshotEvents({
    required List<BalanceSnapshotRow> snapshots,
    required List<BalanceEditLogRow> editLogs,
    required Map<String, AccountRow> accountById,
    required Map<String, String> displayNameById,
  }) {
    if (snapshots.isEmpty) return const [];

    // Latest non-empty note per (accountId, recordDate) using a stable sort
    // that preserves the caller's `(editedAt ASC, rowid ASC)` tie-break order.
    final latestNoteByPair = <(String, String), String>{};
    final indexedLogs = [
      for (var i = 0; i < editLogs.length; i++) (index: i, log: editLogs[i]),
    ]..sort((a, b) {
        final t = a.log.editedAt.compareTo(b.log.editedAt);
        if (t != 0) return t;
        return a.index.compareTo(b.index);
      });
    for (final entry in indexedLogs) {
      final log = entry.log;
      final trimmed = log.note?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        latestNoteByPair[(log.accountId, log.recordDate)] = trimmed;
      }
    }

    // Sort snapshots chronologically, then by account display name.
    final sortedSnapshots = List<BalanceSnapshotRow>.of(snapshots)
      ..sort((a, b) {
        final d = a.recordDate.compareTo(b.recordDate);
        if (d != 0) return d;
        final nameA = displayNameById[a.accountId] ?? a.accountId;
        final nameB = displayNameById[b.accountId] ?? b.accountId;
        return nameA.compareTo(nameB);
      });

    final prevByAccount = <String, int>{};
    final events = <AiSnapshotEvent>[];
    for (final snap in sortedSnapshots) {
      final account = accountById[snap.accountId];
      if (account == null) continue;
      final prevCents = prevByAccount[snap.accountId];
      prevByAccount[snap.accountId] = snap.balanceCents;
      events.add(
        AiSnapshotEvent(
          date: snap.recordDate,
          accountName: displayNameById[snap.accountId]!,
          category: AssetCategory.fromStorage(account.category),
          includeInTotal: account.includeInTotal,
          previousCents: prevCents,
          balanceCents: snap.balanceCents,
          deltaCents: prevCents == null ? null : snap.balanceCents - prevCents,
          note: latestNoteByPair[(snap.accountId, snap.recordDate)],
        ),
      );
    }
    return events;
  }
}
