import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:material_ui/material_ui.dart';

/// In-app reference guide explaining supported spreadsheet formats,
/// WeChat/Alipay/Qianji export paths, single-day separation, and OEM file picker tips.
class ExternalImportGuideScreen extends StatelessWidget {
  const ExternalImportGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = SemanticColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('外部账单适配与导入说明'),
      ),
      body: ListView(
        key: const Key('external_import_guide_list'),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          36 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _GuideCard(
            semantic: semantic,
            theme: theme,
            icon: Icons.table_view_rounded,
            iconColor: semantic.liquid,
            title: '一、支持直接导入的文件格式',
            bullets: const [
              '净界每日资产表 (.csv)：本 App 导出的每日结转明细，可原样跨设备重导迁移。',
              '自建资产余额表 (.csv / .xlsx)：支持宽表（首列“日期”，其余列为各账户余额）或长表（“日期、账户、余额”列）。',
              '银行卡网银流水 (.csv / .xlsx)：包含“交易日期/时间”与“联机余额/账户余额/余额”列时可直接提取每日余额。',
              '微信 / 支付宝 / 钱迹账单：自动识别 UTF-8、GBK 编码及新版微信 .xlsx 文件，自动跳过账单头部说明行。',
            ],
          ),
          const SizedBox(height: 14),
          _GuideCard(
            semantic: semantic,
            theme: theme,
            icon: Icons.event_available_rounded,
            iconColor: semantic.positive,
            title: '二、严格遵守“单日分隔”原则',
            bullets: const [
              '余额快照类表格：若同一自然日（YYYY-MM-DD）内出现多条同账户记录，系统按时间排序只保留当天最后一笔作为日终快照。',
              '微信 / 支付宝 / 钱迹流水（模式 B）：系统先将同一天内的所有收支、退款、互转合成为唯一的每日净变化，单日内多次“左手倒右手”相互抵消，绝不产生盘中波动。',
            ],
          ),
          const SizedBox(height: 14),
          _GuideCard(
            semantic: semantic,
            theme: theme,
            icon: Icons.history_toggle_off_rounded,
            iconColor: semantic.investment,
            title: '三、微信 / 支付宝 / 钱迹导出步骤与模式 B 说明',
            bullets: const [
              '微信支付：我 → 服务 → 钱包 → 账单 → 常见问题 → 下载账单（选择“用于个人对账”，获取 .xlsx 或 .csv）。',
              '支付宝：我的 → 账单 → 右上角“···” → 开具交易流水证明（用于个人对账），或通过支付宝网页版导出 .csv（App 原生支持 GBK）。',
              '钱迹 App：设置 → 导出数据 / 备份 → 导出 Excel 或 CSV 表格（含“时间、类型、金额、账户1、账户2”列）。',
              '模式 B 倒推提醒：流水本身不含当时账户剩余余额，导入时需确认“当前基准余额”。因微信/支付宝账单不包含纯银行卡间转账或直接发放到银行卡的工资，建议优先勾选微信零钱、支付宝余额、花呗或钱迹完整全账户流水；若倒推早期出现负值，系统会自动归零并提示。',
            ],
          ),
          const SizedBox(height: 14),
          _GuideCard(
            semantic: semantic,
            theme: theme,
            icon: Icons.folder_open_rounded,
            iconColor: theme.colorScheme.primary,
            title: '四、OPPO / 华为 / 小米找不到文件怎么办？',
            bullets: const [
              '净界坚持纯本地零权限原则，不索取手机“所有文件访问权限”，而是通过系统安全文件选择器读取你选中的单个文件。',
              '若进入后“最近”页面为空或文件被隐藏，请点击界面顶部的「最近 ▾」下拉菜单，切换到「手机存储 / 下载 (Download)」目录即可直接选中 .json、.csv 或 .xlsx 文件。',
              '导出备份时建议优先选择「保存到手机文件（推荐）」直接存入 Download 目录，下次恢复更易查找。',
            ],
          ),
        ],
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.semantic,
    required this.theme,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.bullets,
  });

  final SemanticColors semantic;
  final ThemeData theme;
  final IconData icon;
  final Color iconColor;
  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: semantic.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: semantic.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < bullets.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '•',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bullets[i],
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            if (i < bullets.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
