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
  });

  final String iconKey;
  final String label;
  final String groupLabel;
  final int defaultAccentColor;

  /// Asset path registered in `pubspec.yaml` under `assets/icons/brands/`.
  String get assetPath => 'assets/icons/brands/$iconKey.svg';
}

/// Registry of all built-in brand and generic SVG account icons.
final class AccountIconRegistry {
  const AccountIconRegistry._();

  static const List<AccountIconPreset> presets = <AccountIconPreset>[
    // 常用支付
    AccountIconPreset(
      iconKey: 'wechat',
      label: '微信',
      groupLabel: '常用支付',
      defaultAccentColor: 0xFF07C160,
    ),
    AccountIconPreset(
      iconKey: 'alipay',
      label: '支付宝',
      groupLabel: '常用支付',
      defaultAccentColor: 0xFF1677FF,
    ),
    // 主要银行
    AccountIconPreset(
      iconKey: 'cmb',
      label: '招商银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFE60012,
    ),
    AccountIconPreset(
      iconKey: 'icbc',
      label: '工商银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFC7000B,
    ),
    AccountIconPreset(
      iconKey: 'ccb',
      label: '建设银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF0066B3,
    ),
    AccountIconPreset(
      iconKey: 'abc',
      label: '农业银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF009977,
    ),
    AccountIconPreset(
      iconKey: 'boc',
      label: '中国银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFB81C22,
    ),
    AccountIconPreset(
      iconKey: 'bocom',
      label: '交通银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF003B79,
    ),
    AccountIconPreset(
      iconKey: 'psbc',
      label: '邮储银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF007A3E,
    ),
    AccountIconPreset(
      iconKey: 'pingan',
      label: '平安银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFFF6600,
    ),
    AccountIconPreset(
      iconKey: 'citic',
      label: '中信银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFD7000F,
    ),
    AccountIconPreset(
      iconKey: 'spdb',
      label: '浦发银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF004098,
    ),
    AccountIconPreset(
      iconKey: 'cib',
      label: '兴业银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF004A98,
    ),
    AccountIconPreset(
      iconKey: 'cmbc',
      label: '民生银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF0068B7,
    ),
    AccountIconPreset(
      iconKey: 'ceb',
      label: '光大银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF6A1B9A,
    ),
    AccountIconPreset(
      iconKey: 'hxb',
      label: '华夏银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFD61F26,
    ),
    AccountIconPreset(
      iconKey: 'cgb',
      label: '广发银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFFC8102E,
    ),
    AccountIconPreset(
      iconKey: 'mybank',
      label: '网商银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF00A0E9,
    ),
    AccountIconPreset(
      iconKey: 'webank',
      label: '微众银行',
      groupLabel: '主要银行',
      defaultAccentColor: 0xFF1E88E5,
    ),
    // 通用分类
    AccountIconPreset(
      iconKey: 'cash',
      label: '现金',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFF10B981,
    ),
    AccountIconPreset(
      iconKey: 'bank_card',
      label: '银行卡',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFF2563EB,
    ),
    AccountIconPreset(
      iconKey: 'credit_card',
      label: '信用卡',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFFE11D48,
    ),
    AccountIconPreset(
      iconKey: 'fund',
      label: '基金',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFF7C3AED,
    ),
    AccountIconPreset(
      iconKey: 'stock',
      label: '股票',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFFEF4444,
    ),
    AccountIconPreset(
      iconKey: 'wealth',
      label: '理财',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFFF59E0B,
    ),
    AccountIconPreset(
      iconKey: 'debt',
      label: '借款/负债',
      groupLabel: '通用分类',
      defaultAccentColor: 0xFFF43F5E,
    ),
  ];

  static final Map<String, AccountIconPreset> _byKey = {
    for (final preset in presets) preset.iconKey: preset,
  };

  /// Returns the preset matching [iconKey], or `null` if custom/unknown.
  static AccountIconPreset? findByKey(String iconKey) => _byKey[iconKey];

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

      return Container(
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
        ),
      );
    }

    final monogram = _extractMonogram(fallbackName);
    final badgeBrightness = ThemeData.estimateBrightnessForColor(accent);
    final foregroundColor = badgeBrightness == Brightness.dark
        ? Colors.white
        : const Color(0xFF0F172A);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: borderRadius,
      ),
      child: Text(
        monogram,
        style: TextStyle(
          color: foregroundColor,
          fontSize: size * 0.46,
          fontWeight: FontWeight.w600,
          height: 1.0,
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
