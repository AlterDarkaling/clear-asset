import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Metadata for a bundled vector brand or category icon.
@immutable
class AccountIconPreset {
  const AccountIconPreset({
    required this.iconKey,
    required this.label,
    required this.groupLabel,
    required this.defaultAccentColor,
    required this.defaultCategory,
    this.isBank = false,
    this.opensBankSubPicker = false,
  });

  final String iconKey;
  final String label;
  final String groupLabel;
  final int defaultAccentColor;
  final AssetCategory defaultCategory;
  final bool isBank;
  final bool opensBankSubPicker;

  /// Asset path registered in `pubspec.yaml` under `assets/icons/brands/`.
  String get assetPath => 'assets/icons/brands/$iconKey.svg';
}

/// Registry of all built-in brand and category SVG account icons.
final class AccountIconRegistry {
  const AccountIconRegistry._();

  static const List<AccountIconPreset> presets = <AccountIconPreset>[
    // 流动资金（顶级常见渠道）
    AccountIconPreset(
      iconKey: 'cash',
      label: '现金',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF10B981,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'wechat',
      label: '微信',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF07C160,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'wechat_lingqiantong',
      label: '微信零钱通',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFFD97706,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'alipay',
      label: '支付宝',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF1677FF,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'yuebao',
      label: '余额宝',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFFEA580C,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'yulibao',
      label: '余利宝',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF1D4ED8,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'bank_card',
      label: '银行卡',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF2563EB,
      defaultCategory: AssetCategory.liquid,
      opensBankSubPicker: true,
    ),
    AccountIconPreset(
      iconKey: 'unionpay',
      label: '云闪付',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFFE21836,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'ecny',
      label: '数字人民币',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFFDC2626,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'qq',
      label: 'QQ钱包',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF12B7F5,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'jd_finance',
      label: '京东金融',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFFE11D48,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'huawei',
      label: '华为钱包',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFFCF0A2C,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'apple',
      label: 'Apple 账户',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF111827,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'paypal',
      label: 'PayPal',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF00457C,
      defaultCategory: AssetCategory.liquid,
    ),
    AccountIconPreset(
      iconKey: 'other_liquid',
      label: '充值/其它',
      groupLabel: '流动资金',
      defaultAccentColor: 0xFF6366F1,
      defaultCategory: AssetCategory.liquid,
    ),

    // 投资理财
    AccountIconPreset(
      iconKey: 'fund',
      label: '基金',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFF7C3AED,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'stock',
      label: '股票',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFFEF4444,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'gold',
      label: '黄金',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFFD97706,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'bond',
      label: '债券',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFF0284C7,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'fixed_income',
      label: '固定收益',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFF4F46E5,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'forex',
      label: '外汇',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFF0EA5E9,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'bitcoin',
      label: '加密货币',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFFF7931A,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'social_security',
      label: '公积金/社保',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFF4F46E5,
      defaultCategory: AssetCategory.investment,
    ),
    AccountIconPreset(
      iconKey: 'wealth',
      label: '其它理财',
      groupLabel: '投资理财',
      defaultAccentColor: 0xFFF59E0B,
      defaultCategory: AssetCategory.investment,
    ),

    // 负债
    AccountIconPreset(
      iconKey: 'credit_card',
      label: '信用卡',
      groupLabel: '负债',
      defaultAccentColor: 0xFFE11D48,
      defaultCategory: AssetCategory.liability,
      opensBankSubPicker: true,
    ),
    AccountIconPreset(
      iconKey: 'huabei',
      label: '花呗',
      groupLabel: '负债',
      defaultAccentColor: 0xFF0284C7,
      defaultCategory: AssetCategory.liability,
    ),
    AccountIconPreset(
      iconKey: 'jiebei',
      label: '借呗',
      groupLabel: '负债',
      defaultAccentColor: 0xFF2563EB,
      defaultCategory: AssetCategory.liability,
    ),
    AccountIconPreset(
      iconKey: 'jd_baitiao',
      label: '京东白条',
      groupLabel: '负债',
      defaultAccentColor: 0xFFDC2626,
      defaultCategory: AssetCategory.liability,
    ),
    AccountIconPreset(
      iconKey: 'meituan',
      label: '美团月付',
      groupLabel: '负债',
      defaultAccentColor: 0xFFEAB308,
      defaultCategory: AssetCategory.liability,
    ),
    AccountIconPreset(
      iconKey: 'douyin',
      label: '抖音月付',
      groupLabel: '负债',
      defaultAccentColor: 0xFF111827,
      defaultCategory: AssetCategory.liability,
    ),
    AccountIconPreset(
      iconKey: 'wechat_fenfu',
      label: '微信分付',
      groupLabel: '负债',
      defaultAccentColor: 0xFF059669,
      defaultCategory: AssetCategory.liability,
    ),
    AccountIconPreset(
      iconKey: 'debt',
      label: '借入/借款',
      groupLabel: '负债',
      defaultAccentColor: 0xFFF43F5E,
      defaultCategory: AssetCategory.liability,
    ),

    // 银行子分类（在点击「银行卡」或「信用卡」后按需展示，不直接铺满首页创建页）
    AccountIconPreset(
      iconKey: 'cmb',
      label: '招商银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFE60012,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'icbc',
      label: '工商银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFC7000B,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'ccb',
      label: '建设银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF0066B3,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'abc',
      label: '农业银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF009977,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'boc',
      label: '中国银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFB81C22,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'bocom',
      label: '交通银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF003B79,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'psbc',
      label: '邮储银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF007A3E,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'pingan',
      label: '平安银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFFF6600,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'citic',
      label: '中信银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFD7000F,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'spdb',
      label: '浦发银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF004098,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'cib',
      label: '兴业银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF004A98,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'cmbc',
      label: '民生银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF0068B7,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'ceb',
      label: '光大银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF6A1B9A,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'hxb',
      label: '华夏银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFD61F26,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'cgb',
      label: '广发银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFC8102E,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'mybank',
      label: '网商银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF00A0E9,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
    AccountIconPreset(
      iconKey: 'webank',
      label: '微众银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF1E88E5,
      defaultCategory: AssetCategory.liquid,
      isBank: true,
    ),
  ];

  static final Map<String, AccountIconPreset> _byKey = {
    for (final preset in presets) preset.iconKey: preset,
  };

  /// Returns the preset matching [iconKey], or `null` if custom/unknown.
  static AccountIconPreset? findByKey(String iconKey) => _byKey[iconKey];

  /// Top-level presets belonging to [category] (banks stay inside sub-picker).
  static List<AccountIconPreset> topLevelPresetsFor(AssetCategory category) {
    return presets
        .where((p) => !p.isBank && p.defaultCategory == category)
        .toList(growable: false);
  }

  /// All specific bank presets shown after tapping 「银行卡」 or 「信用卡」.
  static List<AccountIconPreset> get bankPresets {
    return presets.where((p) => p.isBank).toList(growable: false);
  }

  /// Groups [presets] by [AccountIconPreset.groupLabel] preserving order.
  static Map<String, List<AccountIconPreset>> get groupedPresets {
    final groups = <String, List<AccountIconPreset>>{};
    for (final preset in presets) {
      groups.putIfAbsent(preset.groupLabel, () => <AccountIconPreset>[]).add(
            preset,
          );
    }
    return groups;
  }

  /// Infers the best matching icon preset for an imported account [name].
  static AccountIconPreset inferPresetForName(
    String name, {
    AssetCategory? categoryHint,
  }) {
    final normalized = name.trim().toLowerCase();
    const keywordToKey = <String, String>{
      '微信零钱通': 'wechat_lingqiantong',
      '零钱通': 'wechat_lingqiantong',
      '微信分付': 'wechat_fenfu',
      '分付': 'wechat_fenfu',
      '微信': 'wechat',
      '零钱': 'wechat',
      '余额宝': 'yuebao',
      '余利宝': 'yulibao',
      '花呗': 'huabei',
      '借呗': 'jiebei',
      '京东白条': 'jd_baitiao',
      '白条': 'jd_baitiao',
      '京东': 'jd_finance',
      '美团': 'meituan',
      '抖音': 'douyin',
      '支付宝': 'alipay',
      '云闪付': 'unionpay',
      '数字人民币': 'ecny',
      'qq': 'qq',
      'paypal': 'paypal',
      '招行一卡通': 'cmb',
      '招商': 'cmb',
      '招行': 'cmb',
      '牡丹卡': 'icbc',
      '工商': 'icbc',
      '工行': 'icbc',
      '龙卡通': 'ccb',
      '建设': 'ccb',
      '建行': 'ccb',
      '金穗卡': 'abc',
      '农业': 'abc',
      '农行': 'abc',
      '长城卡': 'boc',
      '中国银行': 'boc',
      '中行': 'boc',
      '太平洋卡': 'bocom',
      '交通': 'bocom',
      '交行': 'bocom',
      '绿卡通': 'psbc',
      '邮储': 'psbc',
      '邮政': 'psbc',
      '平安': 'pingan',
      '中信': 'citic',
      '浦发': 'spdb',
      '兴业': 'cib',
      '民生': 'cmbc',
      '光大': 'ceb',
      '华夏': 'hxb',
      '广发': 'cgb',
      '网商': 'mybank',
      '微众': 'webank',
      '公积金': 'social_security',
      '社保': 'social_security',
      '基金': 'fund',
      '股票': 'stock',
      '证券': 'stock',
      '黄金': 'gold',
      '债券': 'bond',
      '固定收益': 'fixed_income',
      '固收': 'fixed_income',
      '外汇': 'forex',
      '美元': 'forex',
      '比特币': 'bitcoin',
      '加密': 'bitcoin',
      'btc': 'bitcoin',
      '理财': 'wealth',
      '信用卡': 'credit_card',
      '贷记卡': 'credit_card',
      '银行卡': 'bank_card',
      '储蓄卡': 'bank_card',
      '借记卡': 'bank_card',
      '现金': 'cash',
      '借入': 'debt',
      '借款': 'debt',
      '负债': 'debt',
    };

    for (final entry in keywordToKey.entries) {
      if (normalized.contains(entry.key)) {
        final match = _byKey[entry.value];
        if (match != null) return match;
      }
    }

    switch (categoryHint) {
      case AssetCategory.investment:
        return _byKey['wealth']!;
      case AssetCategory.liability:
        return _byKey['debt']!;
      case AssetCategory.liquid:
      case null:
        return _byKey['other_liquid']!;
    }
  }
}

/// Renders a bundled brand SVG icon or a monogram fallback badge.
///
/// Known SVGs are framed in a rounded (`10px`) container with a subtle
/// light-tinted backing plate in Dark Mode so dark-stroke emblems remain sharp.
class AccountIcon extends StatelessWidget {
  const AccountIcon({
    super.key,
    required this.iconKey,
    required this.fallbackName,
    required this.accentColor,
    this.size = 36,
  });

  final String iconKey;
  final String fallbackName;
  final int accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final preset = AccountIconRegistry.findByKey(iconKey);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = Color(accentColor);
    final borderRadius = BorderRadius.circular(10);

    if (preset != null) {
      final plateColor = isDark
          ? Color.alphaBlend(
              accent.withValues(alpha: 0.08),
              const Color(0xFFF1F5F9),
            )
          : accent.withValues(alpha: 0.10);
      final plateBorder = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : const Color(0xFF0F172A).withValues(alpha: 0.06);

      return ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: plateColor,
            borderRadius: borderRadius,
            border: Border.all(color: plateBorder, width: 1),
          ),
          child: SvgPicture.asset(
            preset.assetPath,
            width: size * 0.64,
            height: size * 0.64,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      );
    }

    final monogram = _extractMonogram(fallbackName);
    final badgeBrightness = ThemeData.estimateBrightnessForColor(accent);
    final foregroundColor = badgeBrightness == Brightness.dark
        ? Colors.white
        : const Color(0xFF0F172A);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent,
          borderRadius: borderRadius,
        ),
        child: Text(
          monogram,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: foregroundColor,
            fontSize: size * 0.46,
            fontWeight: FontWeight.w600,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  static String _extractMonogram(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final firstChar = String.fromCharCode(trimmed.runes.first);
    return firstChar.toUpperCase();
  }
}
