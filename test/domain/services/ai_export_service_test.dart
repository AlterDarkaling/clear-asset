import 'dart:convert';

import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/domain/services/ai_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = AiExportService();

  test('AiExportService handles empty portfolio cleanly without crashes', () {
    final report = service.buildReport(
      accounts: const [],
      snapshots: const [],
      editLogs: const [],
      paydayConfig: const PaydayConfig(),
      payCycles: const [],
      adjustments: const [],
      todayKey: '2026-12-24',
      exportedAt: DateTime.utc(2026, 12, 24, 8, 0),
    );

    final md = report.toMarkdown();
    expect(md, contains('# 净界（ClearAsset）个人资产分析报告'));
    expect(md, contains('暂无账户'));
    expect(md, contains('暂无快照记录'));
    expect(md, contains('未启用发薪周期推算'));

    final decoded = jsonDecode(report.toJson()) as Map<String, dynamic>;
    expect(decoded['format'], 'clearasset-ai-report');
    expect(decoded['formatVersion'], 1);
    expect(decoded['currency'], 'CNY');
    expect(decoded['accounts'], isEmpty);
    expect(decoded['monthlyRollups'], isEmpty);
    expect(decoded['snapshotEvents'], isEmpty);
    final overview = decoded['overview'] as Map<String, dynamic>;
    expect(overview.containsKey('allAccountsIncludingExcluded'), isFalse);
  });

  test(
    'AiExportService emits UUID-free Markdown and semantic JSON with exact yuan values, excluded comparison, payday cycles, and sparse events',
    () {
      const idCash = '11111111-1111-4111-8111-111111111111';
      const idFund = '22222222-2222-4222-8222-222222222222';
      const idDebt = '33333333-3333-4333-8333-333333333333';
      const idExcluded = '44444444-4444-4444-8444-444444444444';
      const idDupArchived = '55555555-5555-4555-8555-555555555555';

      final accounts = [
        const AccountRow(
          id: idCash,
          name: '招商银行',
          category: 'liquid',
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          sortOrder: 0,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-10-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idFund,
          name: '沪深300基金',
          category: 'investment',
          iconKey: 'fund',
          accentColor: 0xFFF59E0B,
          sortOrder: 1,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-10-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idDebt,
          name: '花呗',
          category: 'liability',
          iconKey: 'huabei',
          accentColor: 0xFF1677FF,
          sortOrder: 2,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-10-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idExcluded,
          name: '公积金',
          category: 'investment',
          iconKey: 'housing_fund',
          accentColor: 0xFF10B981,
          sortOrder: 3,
          includeInTotal: false,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-10-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idDupArchived,
          name: '招商银行',
          category: 'liquid',
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          sortOrder: 4,
          includeInTotal: true,
          isArchived: true,
          archivedAt: '2026-11-15',
          createdAt: '2026-09-01T00:00:00.000000Z',
        ),
      ];

      final snapshots = [
        const BalanceSnapshotRow(
          accountId: idCash,
          recordDate: '2026-11-09',
          balanceCents: 1000000, // 10000.00
          updatedAt: '2026-11-09T10:00:00.000000Z',
        ),
        const BalanceSnapshotRow(
          accountId: idCash,
          recordDate: '2026-11-30',
          balanceCents: 1200000, // 12000.00
          updatedAt: '2026-11-30T10:00:00.000000Z',
        ),
        const BalanceSnapshotRow(
          accountId: idFund,
          recordDate: '2026-11-30',
          balanceCents: 500000, // 5000.00
          updatedAt: '2026-11-30T10:00:00.000000Z',
        ),
        const BalanceSnapshotRow(
          accountId: idDebt,
          recordDate: '2026-12-10',
          balanceCents: 11100, // 111.00
          updatedAt: '2026-12-10T10:00:00.000000Z',
        ),
        const BalanceSnapshotRow(
          accountId: idExcluded,
          recordDate: '2026-12-10',
          balanceCents: 800000, // 8000.00
          updatedAt: '2026-12-10T10:00:00.000000Z',
        ),
        const BalanceSnapshotRow(
          accountId: idCash,
          recordDate: '2026-12-12',
          balanceCents: 1165800, // 11658.00 (-342.00 vs 12000.00)
          updatedAt: '2026-12-12T10:00:00.000000Z',
        ),
        // Future snapshot must be filtered out
        const BalanceSnapshotRow(
          accountId: idCash,
          recordDate: '2026-12-30',
          balanceCents: 9999999,
          updatedAt: '2026-12-30T10:00:00.000000Z',
        ),
      ];

      final editLogs = [
        const BalanceEditLogRow(
          id: 'log-uuid-1',
          accountId: idCash,
          recordDate: '2026-12-12',
          previousCents: 1200000,
          newCents: 1165800,
          editedAt: '2026-12-12T10:00:00.000000Z',
          note: '房租|水电\n结算',
        ),
      ];

      final payCycles = [
        const PayCycleRow(
          cycleKey: '2026-11',
          startDate: '2026-11-10',
          endDate: '2026-12-09',
          isManualOverride: false,
        ),
      ];

      final adjustments = [
        const CycleAdjustmentRow(
          id: 'adj-uuid-1',
          cycleKey: '2026-11',
          recordDate: '2026-11-10',
          type: 'salary',
          amountCents: 1000000,
          label: '11月工资',
          createdAt: '2026-11-10T09:00:00.000000Z',
        ),
      ];

      final report = service.buildReport(
        accounts: accounts,
        snapshots: snapshots,
        editLogs: editLogs,
        paydayConfig: const PaydayConfig(
          paydayEnabled: true,
          paydayDay: 10,
          defaultSalaryCents: 1000000,
        ),
        payCycles: payCycles,
        adjustments: adjustments,
        todayKey: '2026-12-12',
        exportedAt: DateTime.utc(2026, 12, 12, 10, 0),
      );

      final md = report.toMarkdown();
      final jsonText = report.toJson();

      // Zero UUID leakage in either format.
      for (final uuid in [
        idCash,
        idFund,
        idDebt,
        idExcluded,
        idDupArchived,
        'log-uuid-1',
        'adj-uuid-1',
      ]) {
        expect(md, isNot(contains(uuid)));
        expect(jsonText, isNot(contains(uuid)));
      }

      // Escaped Markdown pipe and collapsed newline in note.
      expect(md, contains(r'房租\|水电 结算'));
      expect(md, contains('含不计入全盘'));
      expect(md, contains('2026-11'));
      expect(md, contains('11月工资'));
      expect(md, isNot(contains('2026-12-30')));

      // Verify exact semantic JSON numbers & structure.
      final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
      final overview = decoded['overview'] as Map<String, dynamic>;
      final included = overview['includedOnly'] as Map<String, dynamic>;
      expect(included['liquidYuan'], '11658.00');
      expect(included['investmentYuan'], '5000.00');
      expect(included['liabilityYuan'], '111.00');
      expect(included['netWorthYuan'], '16547.00');

      final withExcluded =
          overview['allAccountsIncludingExcluded'] as Map<String, dynamic>;
      expect(withExcluded['investmentYuan'], '13000.00');
      expect(withExcluded['netWorthYuan'], '24547.00');

      // Duplicate account names are disambiguated.
      final accountNames = (decoded['accounts'] as List<dynamic>)
          .map((e) => (e as Map<String, dynamic>)['name'])
          .toList();
      expect(accountNames.toSet().length, accountNames.length);

      // Only the 6 non-future actual recorded snapshot dates appear (no flat days).
      final events = decoded['snapshotEvents'] as List<dynamic>;
      expect(events, hasLength(6));
      final dec12Event = events.last as Map<String, dynamic>;
      expect(dec12Event['date'], '2026-12-12');
      expect(dec12Event['deltaYuan'], '-342.00');
      expect(dec12Event['note'], '房租|水电\n结算');

      final cycles = decoded['paydayCycles'] as List<dynamic>;
      expect(cycles, hasLength(1));
      final cycle = cycles.single as Map<String, dynamic>;
      expect(cycle['dataStatus'], 'ready');
      expect(cycle['salaryYuan'], '10000.00');
      expect(cycle['startRefDate'], '2026-11-09');
      expect(cycle['endRefDate'], '2026-11-30');
      expect(cycle['liquidNetDeltaYuan'], '2000.00');
      expect(cycle['estimatedSpendingYuan'], '8000.00');
      expect(cycle['isInProgress'], isFalse);
      expect(cycle['hasNegativeSpendingWarning'], isFalse);
    },
  );

  test(
    'AiExportService handles in-progress payday cycles, negative cents, null debt ratio, duplicate name collisions, backslash-pipe escaping, and stable same-timestamp note tie-break',
    () {
      const idA = 'acc-a';
      const idB = 'acc-b';
      const idC = 'acc-c';
      const idDebt = 'acc-debt';

      final accounts = [
        const AccountRow(
          id: idA,
          name: '招商银行',
          category: 'liquid',
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          sortOrder: 0,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-11-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idB,
          name: '招商银行',
          category: 'liquid',
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          sortOrder: 1,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-11-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idC,
          name: '招商银行(#1)',
          category: 'liquid',
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          sortOrder: 2,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-11-01T00:00:00.000000Z',
        ),
        const AccountRow(
          id: idDebt,
          name: '信用卡',
          category: 'liability',
          iconKey: 'credit_card',
          accentColor: 0xFF6366F1,
          sortOrder: 3,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-11-01T00:00:00.000000Z',
        ),
      ];

      final snapshots = [
        const BalanceSnapshotRow(
          accountId: idA,
          recordDate: '2026-12-09',
          balanceCents: 100,
          updatedAt: '2026-12-09T10:00:00.000000Z',
        ),
        // +5 cents delta on Dec 10? Actually test -5 cents: 100 -> 95
        const BalanceSnapshotRow(
          accountId: idA,
          recordDate: '2026-12-10',
          balanceCents: 95,
          updatedAt: '2026-12-10T10:00:00.000000Z',
        ),
        // Put liability > assets so net worth is negative; test zero-asset debt ratio separately
        const BalanceSnapshotRow(
          accountId: idDebt,
          recordDate: '2026-12-10',
          balanceCents: 500,
          updatedAt: '2026-12-10T10:00:00.000000Z',
        ),
      ];

      // Two logs with the exact same editedAt; later entry (by order/rowid) wins.
      final editLogs = [
        const BalanceEditLogRow(
          id: 'log-1',
          accountId: idA,
          recordDate: '2026-12-10',
          previousCents: 100,
          newCents: 95,
          editedAt: '2026-12-10T10:00:00.000000Z',
          note: '旧备注',
        ),
        const BalanceEditLogRow(
          id: 'log-2',
          accountId: idA,
          recordDate: '2026-12-10',
          previousCents: 100,
          newCents: 95,
          editedAt: '2026-12-10T10:00:00.000000Z',
          note: r'路径\|测试',
        ),
      ];

      final report = service.buildReport(
        accounts: accounts,
        snapshots: snapshots,
        editLogs: editLogs,
        paydayConfig: const PaydayConfig(paydayEnabled: true, paydayDay: 10),
        payCycles: const [
          PayCycleRow(
            cycleKey: '2026-12',
            startDate: '2026-12-10',
            endDate: '2027-01-09',
            isManualOverride: false,
          ),
        ],
        adjustments: const [],
        todayKey: '2026-12-15',
        exportedAt: DateTime.utc(2026, 12, 15, 8, 0),
      );

      final md = report.toMarkdown();
      expect(md, contains('进行中'));
      expect(md, contains(r'路径\\\|测试'));
      expect(md, isNot(contains('旧备注')));

      final decoded = jsonDecode(report.toJson()) as Map<String, dynamic>;
      expect(decoded['percentUnit'], 'percent_string_1dp');

      // Guaranteed unique display names even when an account is literally named "招商银行(#1)".
      final names = (decoded['accounts'] as List<dynamic>)
          .map((e) => (e as Map<String, dynamic>)['name'] as String)
          .toList();
      expect(names.toSet().length, names.length);

      // In-progress cycle properly reports startRefDate/endRefDate & isInProgress (capped at actual snapshot 2026-12-10).
      final cycle =
          (decoded['paydayCycles'] as List<dynamic>).single as Map<String, dynamic>;
      expect(cycle['isInProgress'], isTrue);
      expect(cycle['dataStatus'], 'ready');
      expect(cycle['startRefDate'], '2026-12-09');
      expect(cycle['endRefDate'], '2026-12-10');

      // Negative small delta (-5 cents -> "-0.05") and latest same-timestamp note.
      final events = decoded['snapshotEvents'] as List<dynamic>;
      final dec10A = events.firstWhere(
        (e) => (e as Map<String, dynamic>)['date'] == '2026-12-10' &&
            e['category'] == 'liquid',
      ) as Map<String, dynamic>;
      expect(dec10A['deltaYuan'], '-0.05');
      expect(dec10A['note'], r'路径\|测试');
      expect(dec10A['includeInTotal'], isTrue);

      // Zero assets with liability yields null debtRatio.
      final debtOnlyReport = service.buildReport(
        accounts: [accounts.last],
        snapshots: [snapshots.last],
        editLogs: const [],
        paydayConfig: const PaydayConfig(),
        payCycles: const [],
        adjustments: const [],
        todayKey: '2026-12-15',
      );
      final debtDecoded =
          jsonDecode(debtOnlyReport.toJson()) as Map<String, dynamic>;
      final debtOverview = (debtDecoded['overview'] as Map<String, dynamic>)[
          'includedOnly'] as Map<String, dynamic>;
      expect(debtOverview['debtRatioPercent'], isNull);
    },
  );

  test(
    'AiExportService includes recent exclusion breakdown, adjustment windowStatus, null non-ready cycle totals, and scheduled payday fallback',
    () {
      const idCash = 'cash-1';
      final accounts = [
        const AccountRow(
          id: idCash,
          name: '招商银行',
          category: 'liquid',
          iconKey: 'cmb',
          accentColor: 0xFFE60012,
          sortOrder: 0,
          includeInTotal: true,
          isArchived: false,
          archivedAt: null,
          createdAt: '2026-10-01T00:00:00.000000Z',
        ),
      ];
      final snapshots = [
        const BalanceSnapshotRow(
          accountId: idCash,
          recordDate: '2026-12-16',
          balanceCents: 1000000,
          updatedAt: '2026-12-16T10:00:00.000000Z',
        ),
        const BalanceSnapshotRow(
          accountId: idCash,
          recordDate: '2026-12-20',
          balanceCents: 1800000, // +8000 raw, with +10000 salary -> -2000 spending
          updatedAt: '2026-12-20T10:00:00.000000Z',
        ),
      ];
      final adjustments = [
        const CycleAdjustmentRow(
          id: 'adj-in',
          cycleKey: null,
          recordDate: '2026-12-17',
          type: 'salary',
          amountCents: 1000000,
          label: '实发工资',
          createdAt: '2026-12-17T09:00:00.000000Z',
        ),
        // After endRefDate (2026-12-20) -> pending_balance
        const CycleAdjustmentRow(
          id: 'adj-pending',
          cycleKey: null,
          recordDate: '2026-12-22',
          type: 'other_inflow',
          amountCents: 20000,
          label: '报销待记账',
          createdAt: '2026-12-22T09:00:00.000000Z',
        ),
        // In non-ready cycle 2026-11 (no snapshots in Nov) -> uncounted
        const CycleAdjustmentRow(
          id: 'adj-nov',
          cycleKey: null,
          recordDate: '2026-11-20',
          type: 'salary',
          amountCents: 900000,
          label: '上月工资',
          createdAt: '2026-11-20T09:00:00.000000Z',
        ),
      ];
      final payCycles = [
        const PayCycleRow(
          cycleKey: '2026-11',
          startDate: '2026-11-17',
          endDate: '2026-12-16',
          isManualOverride: false,
        ),
        const PayCycleRow(
          cycleKey: '2026-12',
          startDate: '2026-12-17',
          endDate: '2027-01-16',
          isManualOverride: false,
        ),
      ];

      final report = service.buildReport(
        accounts: accounts,
        snapshots: snapshots,
        editLogs: const [],
        paydayConfig: const PaydayConfig(paydayEnabled: true, paydayDay: 17),
        payCycles: payCycles,
        adjustments: adjustments,
        todayKey: '2026-12-23',
        exportedAt: DateTime.utc(2026, 12, 23, 8, 0),
      );

      final md = report.toMarkdown();
      expect(md, contains('账面变化 `+8000.00` 元'));
      expect(md, contains('净排除入账 `+10000.00` 元'));
      expect(md, contains('[待更新余额生效]'));
      expect(md, contains('[含于期初基准]'));

      final decoded = jsonDecode(report.toJson()) as Map<String, dynamic>;
      final recent = (decoded['overview'] as Map<String, dynamic>)['recentComparison']
          as Map<String, dynamic>;
      final sinceLast = recent['sinceLastRecord'] as Map<String, dynamic>;
      expect(sinceLast['rawDeltaYuan'], '8000.00');
      expect(sinceLast['adjustmentCount'], 1);
      expect(sinceLast['excludedInflowYuan'], '10000.00');
      expect(sinceLast['deltaYuan'], '-2000.00');

      final cycles = decoded['paydayCycles'] as List<dynamic>;
      final novCycle = cycles[0] as Map<String, dynamic>;
      expect(novCycle['dataStatus'], 'baselineOnly');
      expect(novCycle['salaryYuan'], isNull);
      expect(novCycle['liquidNetDeltaYuan'], isNull);
      expect(
        ((novCycle['adjustments'] as List<dynamic>).single
            as Map<String, dynamic>)['windowStatus'],
        'in_opening_baseline',
      );

      final decCycle = cycles[1] as Map<String, dynamic>;
      expect(decCycle['dataStatus'], 'ready');
      final decAdjs = decCycle['adjustments'] as List<dynamic>;
      expect((decAdjs[0] as Map<String, dynamic>)['windowStatus'], 'included');
      expect(
        (decAdjs[1] as Map<String, dynamic>)['windowStatus'],
        'pending_balance',
      );

      // Even when payCycles is empty (Analytics never opened), paydayEnabled
      // falls back to scheduled start date 2026-12-17 for recentComparison.
      final noCycleReport = service.buildReport(
        accounts: accounts,
        snapshots: snapshots,
        editLogs: const [],
        paydayConfig: const PaydayConfig(paydayEnabled: true, paydayDay: 17),
        payCycles: const [],
        adjustments: adjustments,
        todayKey: '2026-12-23',
      );
      expect(noCycleReport.recentComparison.isCycleScoped, isTrue);
      expect(
        noCycleReport.recentComparison.sincePeriodStart?.startRefDate,
        '2026-12-16',
      );
    },
  );
}
