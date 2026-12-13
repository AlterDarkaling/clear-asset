import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/services/tabular_import_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = TabularImportService();
  const todayKey = '2026-12-13';

  Uint8List utf8Bytes(String s) => Uint8List.fromList(utf8.encode(s));

  group('TabularImportService - Homogeneous Snapshots', () {
    test('parses ClearAsset exported CSV and compacts constant carry-forward rows', () {
      const csv = '\uFEFF日期,总资产,流动资金,投资理财,总负债,净资产,招商银行,支付宝\n'
          '2026-12-10,1000.00,1000.00,0.00,0.00,1000.00,1000.00,0.00\n'
          '2026-12-11,1000.00,1000.00,0.00,0.00,1000.00,1000.00,0.00\n'
          '2026-12-12,1500.00,1500.00,0.00,0.00,1500.00,1200.00,300.00\n'
          '2026-12-13,1500.00,1500.00,0.00,0.00,1500.00,1200.00,300.00\n';

      final parsed = service.parseFile(
        fileName: 'clearasset-daily-2026-12-13.csv',
        bytes: utf8Bytes(csv),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.clearAssetDailyCsv);
      expect(parsed.isModeB, isFalse);
      expect(parsed.accounts.length, 2);

      final cmb = parsed.accounts.firstWhere((a) => a.sourceName == '招商银行');
      expect(cmb.suggestedIconKey, 'cmb');
      // 12-10 (1000), 12-12 (1200), 12-13 (1200 trailing) -> 12-11 compacted out
      expect(
        cmb.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 100000),
          ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 120000),
          ImportedDaySnapshot(dateKey: '2026-12-13', balanceCents: 120000),
        ],
      );

      final alipay = parsed.accounts.firstWhere((a) => a.sourceName == '支付宝');
      // Leading 0.00 rows dropped cleanly until 12-12
      expect(
        alipay.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 30000),
          ImportedDaySnapshot(dateKey: '2026-12-13', balanceCents: 30000),
        ],
      );
    });

    test('generic long snapshot CSV collapses intraday duplicates to latest row of each calendar day', () {
      const csv = '日期,账户,余额,大类\n'
          '2026-12-12 21:15:00,微信,2300.00,流动资金\n'
          '2026-12-12 09:00:00,微信,1800.00,流动资金\n'
          '2026-12-11,沪深300基金,5000.00,投资理财\n';

      final parsed = service.parseFile(
        fileName: 'manual.csv',
        bytes: utf8Bytes(csv),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.genericSnapshotLong);
      final wechat = parsed.accounts.firstWhere((a) => a.sourceName == '微信');
      expect(wechat.homogeneousSnapshots, const [
        ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 230000),
      ]);
      final fund = parsed.accounts.firstWhere((a) => a.sourceName == '沪深300基金');
      expect(fund.suggestedCategory, AssetCategory.investment);
      expect(fund.suggestedIconKey, 'fund');
    });

    test('bank statement CSV with 联机余额 collapses same-day rows and infers bank name from preamble', () {
      const csv = '招商银行交易流水明细\n'
          '交易日期,交易时间,收入,支出,联机余额\n'
          '2026-12-12,08:30:00,0,100.00,9900.00\n'
          '2026-12-12,17:45:00,200.00,0,10100.00\n';

      final parsed = service.parseFile(
        fileName: 'statement.csv',
        bytes: utf8Bytes(csv),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.bankStatementWithBalance);
      expect(parsed.accounts.single.sourceName, '招商银行');
      expect(parsed.accounts.single.homogeneousSnapshots, const [
        ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 1010000),
      ]);
    });
  });

  group('TabularImportService - Mode B Anchor Back-Calculation', () {
    test('WeChat bill collapses intraday transactions per day and accurately back-calculates from anchor', () {
      const wechatCsv = '微信支付账单明细\n'
          '微信号：test\n'
          '----------------------微信支付账单明细列表--------------------\n'
          '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态\n'
          '2026-12-12 20:00:00,商户消费,美团,晚餐,支出,¥10.00,零钱,支付成功\n'
          '2026-12-12 09:00:00,微信红包,朋友,红包,收入,¥50.00,零钱,已存入零钱\n'
          '2026-12-10 14:00:00,商户消费,超市,购物,支出,¥20.00,零钱,支付成功\n'
          '2026-12-10 15:00:00,商户消费,失败订单,测试,支出,¥999.00,零钱,交易关闭\n';

      final parsed = service.parseFile(
        fileName: 'wechat.csv',
        bytes: utf8Bytes(wechatCsv),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.wechatBill);
      expect(parsed.isModeB, isTrue);

      final wechat = parsed.accounts.single;
      expect(wechat.sourceName, '微信零钱');
      expect(wechat.suggestedIconKey, 'wechat');
      // 12-10 net: -2000; 12-12 net: +5000 - 1000 = +4000
      expect(wechat.modeBDailyDeltas.length, 2);
      expect(wechat.modeBDailyDeltas[0].dateKey, '2026-12-10');
      expect(wechat.modeBDailyDeltas[0].cashFlowDeltaCents, -2000);
      expect(wechat.modeBDailyDeltas[1].dateKey, '2026-12-12');
      expect(wechat.modeBDailyDeltas[1].cashFlowDeltaCents, 4000);

      // Anchor today (12-13) = 100.00 (10000 cents)
      final result = service.buildSnapshotsForModeB(
        account: wechat,
        anchorDateKey: todayKey,
        anchorBalanceCents: 10000,
        isLiability: false,
      );
      expect(result.clampedNegativeDaysCount, 0);
      // Opening 12-09: 8000 -> 12-10 (-2000): 6000 -> 12-12 (+4000): 10000 -> 12-13: 10000
      expect(
        result.snapshots,
        const [
          ImportedDaySnapshot(dateKey: '2026-12-09', balanceCents: 8000),
          ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 6000),
          ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 10000),
          ImportedDaySnapshot(dateKey: '2026-12-13', balanceCents: 10000),
        ],
      );
    });

    test('Alipay GBK bill decodes GBK and handles liability (花呗) inverted debt sign', () {
      const alipayCsv = '支付宝交易记录明细查询\n'
          '交易时间,交易分类,交易对方,商品说明,收/支,金额,收/付款方式,交易状态\n'
          '2026-12-12 11:00:00,餐饮,麦当劳,午餐,支出,35.00,花呗&红包,交易成功\n'
          '2026-12-11 10:00:00,退款,淘宝,退货,收入,15.00,花呗,退款成功\n';

      final parsed = service.parseFile(
        fileName: 'alipay_record.csv',
        bytes: Uint8List.fromList(gbk.encode(alipayCsv)),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.alipayBill);
      expect(parsed.encoding, 'GBK');
      final huabei = parsed.accounts.single;
      expect(huabei.sourceName, '花呗');
      expect(huabei.suggestedCategory, AssetCategory.liability);

      // Anchor today debt = 100.00 (10000 cents)
      // 12-12 spend 35 => debt increased by +3500 => end of 12-11 debt was 6500
      // 12-11 refund 15 => debt decreased by -1500 => end of 12-10 opening debt was 8000
      final result = service.buildSnapshotsForModeB(
        account: huabei,
        anchorDateKey: todayKey,
        anchorBalanceCents: 10000,
        isLiability: true,
      );
      expect(
        result.snapshots,
        const [
          ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 8000),
          ImportedDaySnapshot(dateKey: '2026-12-11', balanceCents: 6500),
          ImportedDaySnapshot(dateKey: '2026-12-12', balanceCents: 10000),
          ImportedDaySnapshot(dateKey: '2026-12-13', balanceCents: 10000),
        ],
      );
    });

    test('Qianji bill cancels same-day round-trip transfers and clamps negative back-calc days with warning', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,手续费\n'
          '2026-12-12 10:00:00,转账,转账,500.00,招商银行,微信,0\n'
          '2026-12-12 16:00:00,转账,转账,500.00,微信,招商银行,0\n'
          '2026-12-11 09:00:00,工资,收入,3000.00,招商银行,,0\n';

      final parsed = service.parseFile(
        fileName: 'qianji_export.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.qianjiBill);
      final cmb = parsed.accounts.firstWhere((a) => a.sourceName == '招商银行');
      final d12 = cmb.modeBDailyDeltas.firstWhere((d) => d.dateKey == '2026-12-12');
      // Same-day out 500 + in 500 cancels strictly to 0
      expect(d12.cashFlowDeltaCents, 0);

      // Anchor today balance only 1000 (smaller than 3000 salary) -> historical 12-10 clamps to 0
      final result = service.buildSnapshotsForModeB(
        account: cmb,
        anchorDateKey: todayKey,
        anchorBalanceCents: 100000,
        isLiability: false,
      );
      expect(result.clampedNegativeDaysCount, 1);
      expect(result.snapshots.first.balanceCents, 0);
      expect(result.snapshots.last.balanceCents, 100000);
      expect(parsed.format.shortNote, '钱迹账单');
    });

    test('Qianji bill extracts exact balances from 平账 notes while keeping regular flow accounts in Mode B', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,备注\n'
          '2026-12-08 09:00:00,其它,支出,255.00,微信零钱通,,平账(470.0 ~ 215.0)\n'
          '2026-12-08 18:00:00,其它,收入,16.00,微信零钱通,,平账(215.0 ~ 231.0)\n'
          '2026-12-10 12:00:00,其它,支出,10.00,微信零钱通,,平账(231.0 ~ 221.0)\n'
          '2026-12-12 08:00:00,餐饮,支出,30.00,招商银行,,早餐\n';

      final parsed = service.parseFile(
        fileName: 'qianji_reconcile.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      expect(parsed.format, ImportSourceFormat.qianjiBill);
      final lqt = parsed.accounts.firstWhere((a) => a.sourceName == '微信零钱通');
      expect(lqt.isModeB, isFalse);
      expect(
        lqt.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(
            dateKey: '2026-12-08',
            balanceCents: 23100,
            previousBalanceCents: 47000,
          ),
          ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 22100),
        ],
      );

      final cmb = parsed.accounts.firstWhere((a) => a.sourceName == '招商银行');
      expect(cmb.isModeB, isTrue);
      expect(cmb.homogeneousSnapshots, isEmpty);
      expect(cmb.modeBDailyDeltas.single.cashFlowDeltaCents, -3000);
    });

    test('Qianji bill preserves regular flows before and after 平账 on the same account', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,备注\n'
          '2026-12-10 12:00:00,餐饮,支出,15.00,微信零钱通,,午餐\n'
          '2026-12-09 10:00:00,红包,收入,20.00,微信零钱通,,红包\n'
          '2026-12-08 18:00:00,其它,收入,16.00,微信零钱通,,平账(215.0 ~ 231.0)\n'
          '2026-12-07 09:00:00,购物,支出,30.00,微信零钱通,,日用品\n';

      final parsed = service.parseFile(
        fileName: 'qianji_mixed.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      final lqt = parsed.accounts.singleWhere((a) => a.sourceName == '微信零钱通');
      expect(lqt.isModeB, isFalse);
      expect(
        lqt.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(dateKey: '2026-12-06', balanceCents: 24500),
          ImportedDaySnapshot(dateKey: '2026-12-07', balanceCents: 21500),
          ImportedDaySnapshot(dateKey: '2026-12-08', balanceCents: 23100),
          ImportedDaySnapshot(dateKey: '2026-12-09', balanceCents: 25100),
          ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 23600),
        ],
      );
    });

    test('Qianji bill reconciles negative liability 平账 and repayments as positive debt snapshots', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,备注\n'
          '2026-12-05 15:46:14,其它,收入,1579.00,花呗,,平账(-1690.0 ~ -111.0)\n'
          '2026-08-05 10:42:55,其它,还款,2819.00,支付宝,花呗,\n'
          '2026-07-23 11:12:00,其它,支出,2819.00,花呗,,平账(0.0 ~ -2819.0)\n'
          '2026-05-05 16:13:46,其它,还款,445.00,花嫁,花呗,\n'
          '2026-04-07 14:53:57,其它,还款,448.00,支付宝,花呗,\n'
          '2026-03-05 19:44:41,其它,收入,1307.00,花呗,,平账(-2200.0 ~ -893.0)\n';

      final parsed = service.parseFile(
        fileName: 'qianji_liability.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      final huabei = parsed.accounts.singleWhere((a) => a.sourceName == '花呗');
      expect(huabei.isModeB, isFalse);
      expect(huabei.suggestedCategory, AssetCategory.liability);
      expect(
        huabei.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(
            dateKey: '2026-03-05',
            balanceCents: 89300,
            previousBalanceCents: 220000,
          ),
          ImportedDaySnapshot(dateKey: '2026-04-07', balanceCents: 44500),
          ImportedDaySnapshot(dateKey: '2026-05-05', balanceCents: 0),
          ImportedDaySnapshot(dateKey: '2026-07-23', balanceCents: 281900),
          ImportedDaySnapshot(dateKey: '2026-08-05', balanceCents: 0),
          ImportedDaySnapshot(dateKey: '2026-12-05', balanceCents: 11100),
        ],
      );
    });

    test('Qianji bill auto-detects custom-named liability accounts from negative 平账', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,备注\n'
          '2026-12-05 10:00:00,其它,支出,500.00,小白卡,,平账(0.0 ~ -500.0)\n';

      final parsed = service.parseFile(
        fileName: 'qianji_custom_liability.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      final card = parsed.accounts.singleWhere((a) => a.sourceName == '小白卡');
      expect(card.isModeB, isFalse);
      expect(card.suggestedCategory, AssetCategory.liability);
      expect(card.suggestedIconKey, 'credit_card');
      expect(
        card.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(
            dateKey: '2026-12-05',
            balanceCents: 50000,
            previousBalanceCents: 0,
          ),
        ],
      );
    });

    test('Qianji bill isolates empty 账户1 rows as unassigned and places them last', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,备注\n'
          '2026-12-10 12:00:00,其它,支出,100.00,微信零钱通,,平账(300.0 ~ 200.0)\n'
          '2024-04-26 19:29:02,餐饮,支出,25.00,,,外卖\n';

      final parsed = service.parseFile(
        fileName: 'qianji_unassigned.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      expect(parsed.accounts.length, 2);
      expect(parsed.accounts.first.sourceName, '微信零钱通');
      expect(parsed.accounts.first.isUnassignedAccount, isFalse);
      expect(parsed.accounts.last.sourceName, '未指定账户');
      expect(parsed.accounts.last.isUnassignedAccount, isTrue);
      expect(parsed.accounts.last.isModeB, isTrue);
    });

    test('Qianji bill preserves chronological closing balance for same-second reverse-ordered rows', () {
      const qianjiCsv = '时间,分类,类型,金额,账户1,账户2,备注\n'
          '2026-12-10 12:00:00,其它,支出,50.00,支付宝,,平账(200.0 ~ 150.0)\n'
          '2026-12-10 12:00:00,其它,收入,100.00,支付宝,,平账(100.0 ~ 200.0)\n'
          '2026-12-09 10:00:00,其它,收入,100.00,支付宝,,平账(0.0 ~ 100.0)\n';

      final parsed = service.parseFile(
        fileName: 'qianji_same_second_desc.csv',
        bytes: utf8Bytes(qianjiCsv),
        todayKey: todayKey,
      );

      final alipay = parsed.accounts.singleWhere((a) => a.sourceName == '支付宝');
      expect(
        alipay.homogeneousSnapshots,
        const [
          ImportedDaySnapshot(
            dateKey: '2026-12-09',
            balanceCents: 10000,
            previousBalanceCents: 0,
          ),
          ImportedDaySnapshot(dateKey: '2026-12-10', balanceCents: 15000),
        ],
      );
    });

    test('AccountIconRegistry maps 固定收益 and 龙卡通 accurately', () {
      final fixedIncome = AccountIconRegistry.inferPresetForName('固定收益');
      expect(fixedIncome.iconKey, 'fixed_income');
      expect(fixedIncome.defaultCategory, AssetCategory.investment);

      final longKaTong = AccountIconRegistry.inferPresetForName('龙卡通');
      expect(longKaTong.iconKey, 'ccb');
      expect(longKaTong.defaultCategory, AssetCategory.liquid);
    });
  });
}
