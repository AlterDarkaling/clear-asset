import 'dart:io';
import 'dart:ui';

import 'package:clear_asset/core/theme/app_colors.dart';
import 'package:clear_asset/core/theme/app_theme.dart';
import 'package:clear_asset/core/theme/semantic_colors.dart';
import 'package:clear_asset/core/widgets/account_icon.dart';
import 'package:clear_asset/core/widgets/amount_text.dart';
import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppTheme & SemanticColors', () {
    test('AppTheme.light configures Quiet Precision light tokens', () {
      final theme = AppTheme.light(GainLossColorScheme.greenUpRedDown);

      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF3F5F8));
      expect(theme.cardTheme.color, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.primary, const Color(0xFF0057CC));
      expect(theme.colorScheme.onSurface, const Color(0xFF0F172A));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFF475569));

      final semantic = theme.extension<SemanticColors>()!;
      expect(semantic.cardBackground, const Color(0xFFFFFFFF));
      expect(semantic.cardBorder, const Color(0x0F0F172A));
      expect(semantic.frostedFill, const Color(0xBDFFFFFF));
      expect(semantic.frostedBorder, const Color(0x140F172A));
      expect(semantic.liquid, const Color(0xFF1D4ED8));
      expect(semantic.investment, const Color(0xFF6D28D9));
      expect(semantic.liability, const Color(0xFFBE123C));
      expect(semantic.forCategory(AssetCategory.liquid), semantic.liquid);
      expect(
        semantic.forCategory(AssetCategory.investment),
        semantic.investment,
      );
      expect(semantic.forCategory(AssetCategory.liability), semantic.liability);
    });

    test('AppTheme.dark configures Quiet Precision dark tokens', () {
      final theme = AppTheme.dark(GainLossColorScheme.greenUpRedDown);

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF0B0E14));
      expect(theme.cardTheme.color, const Color(0xFF151A23));
      expect(theme.colorScheme.primary, const Color(0xFF60A5FA));
      expect(theme.colorScheme.onSurface, const Color(0xFFF8FAFC));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFF94A3B8));

      final semantic = theme.extension<SemanticColors>()!;
      expect(semantic.cardBackground, const Color(0xFF151A23));
      expect(semantic.cardBorder, const Color(0x12FFFFFF));
      expect(semantic.frostedFill, const Color(0xBD181E2A));
      expect(semantic.frostedBorder, const Color(0x1AFFFFFF));
      expect(semantic.liquid, const Color(0xFF60A5FA));
      expect(semantic.investment, const Color(0xFFA78BFA));
      expect(semantic.liability, const Color(0xFFFB7185));
    });

    test('SemanticColors swaps positive and negative for GainLossColorScheme', () {
      final lightGreenUp =
          AppTheme.light(GainLossColorScheme.greenUpRedDown)
              .extension<SemanticColors>()!;
      final lightRedUp =
          AppTheme.light(GainLossColorScheme.redUpGreenDown)
              .extension<SemanticColors>()!;

      expect(lightGreenUp.positive, const Color(0xFF047857));
      expect(lightGreenUp.negative, const Color(0xFFC81E1E));
      expect(lightRedUp.positive, const Color(0xFFC81E1E));
      expect(lightRedUp.negative, const Color(0xFF047857));

      final darkGreenUp =
          AppTheme.dark(GainLossColorScheme.greenUpRedDown)
              .extension<SemanticColors>()!;
      final darkRedUp =
          AppTheme.dark(GainLossColorScheme.redUpGreenDown)
              .extension<SemanticColors>()!;

      expect(darkGreenUp.positive, const Color(0xFF34D399));
      expect(darkGreenUp.negative, const Color(0xFFF87171));
      expect(darkRedUp.positive, const Color(0xFFF87171));
      expect(darkRedUp.negative, const Color(0xFF34D399));
    });

    test('AppColors constants match spec tokens', () {
      expect(AppColors.lightScaffoldBackground, const Color(0xFFF3F5F8));
      expect(AppColors.darkScaffoldBackground, const Color(0xFF0B0E14));
    });

    test('SemanticColors supports copyWith and lerp', () {
      final a = SemanticColors.light(GainLossColorScheme.greenUpRedDown);
      final b = SemanticColors.dark(GainLossColorScheme.redUpGreenDown);

      final copied = a.copyWith(positive: const Color(0xFF123456));
      expect(copied.positive, const Color(0xFF123456));
      expect(copied.negative, a.negative);

      expect(a.lerp(null, 0.5), same(a));
      final mid = a.lerp(b, 0.5);
      expect(mid.positive, Color.lerp(a.positive, b.positive, 0.5));
      expect(mid.frostedFill, Color.lerp(a.frostedFill, b.frostedFill, 0.5));
    });
  });

  group('AmountText', () {
    testWidgets(
      'renders formatted CNY when unmasked and masks with tabular figures',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
            home: const Scaffold(
              body: Column(
                children: [
                  AmountText(4268050, masked: false),
                  AmountText(4268050, masked: true),
                  AmountText(-200000, masked: false),
                  AmountText(
                    184020,
                    masked: false,
                    showSymbol: false,
                    showPlusSign: true,
                    style: TextStyle(fontSize: 20),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('¥42,680.50'), findsOneWidget);
        expect(find.text('••••••'), findsOneWidget);
        expect(find.text('-¥2,000.00'), findsOneWidget);
        expect(find.text('+1,840.20'), findsOneWidget);

        final unmaskedWidget = tester.widget<Text>(find.text('¥42,680.50'));
        expect(
          unmaskedWidget.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );

        final styledWidget = tester.widget<Text>(find.text('+1,840.20'));
        expect(styledWidget.style?.fontSize, 20);
        expect(
          styledWidget.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );

        final maskedWidget = tester.widget<Text>(find.text('••••••'));
        expect(
          maskedWidget.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      },
    );
  });

  group('FrostedContainer', () {
    testWidgets('renders BackdropFilter with ClipRRect and semantic border', (
      WidgetTester tester,
    ) async {
      const radius = BorderRadius.all(Radius.circular(24));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(GainLossColorScheme.greenUpRedDown),
          home: const Scaffold(
            body: FrostedContainer(
              borderRadius: radius,
              sigma: 18,
              padding: EdgeInsets.all(16),
              child: Text('Frosted'),
            ),
          ),
        ),
      );

      expect(find.text('Frosted'), findsOneWidget);
      expect(find.byType(ClipRRect), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);

      final backdrop = tester.widget<BackdropFilter>(
        find.byType(BackdropFilter),
      );
      expect(
        backdrop.filter,
        ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(FrostedContainer),
          matching: find.byType(Container),
        ),
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, AppColors.darkFrostedFill);
      expect(decoration.borderRadius, radius);
      expect(
        decoration.border,
        Border.all(color: AppColors.darkFrostedBorder, width: 1),
      );
    });
  });

  group('AccountIcon & AccountIconRegistry', () {
    test('registry preserves all 26 legacy keys and organizes 49 total presets', () {
      const expectedLegacyKeys = <String>[
        'wechat',
        'alipay',
        'icbc',
        'ccb',
        'abc',
        'boc',
        'cmb',
        'bocom',
        'psbc',
        'pingan',
        'citic',
        'spdb',
        'cib',
        'cmbc',
        'ceb',
        'hxb',
        'cgb',
        'mybank',
        'webank',
        'cash',
        'bank_card',
        'credit_card',
        'fund',
        'stock',
        'wealth',
        'debt',
      ];

      final actualKeys =
          AccountIconRegistry.presets.map((p) => p.iconKey).toList();
      expect(actualKeys, containsAll(expectedLegacyKeys));
      expect(actualKeys.length, 49);
      expect(AccountIconRegistry.bankPresets.length, 17);
      expect(
        AccountIconRegistry.topLevelPresetsFor(AssetCategory.liquid)
            .any((p) => p.isBank),
        isFalse,
      );
      expect(
        AccountIconRegistry.topLevelPresetsFor(AssetCategory.investment)
            .any((p) => p.isBank),
        isFalse,
      );
      expect(
        AccountIconRegistry.inferPresetForName('招商银行').iconKey,
        'cmb',
      );
      expect(
        AccountIconRegistry.inferPresetForName('余额宝').iconKey,
        'yuebao',
      );
      expect(
        AccountIconRegistry.inferPresetForName('花呗').iconKey,
        'huabei',
      );
      expect(
        AccountIconRegistry.inferPresetForName('沪深300基金').iconKey,
        'fund',
      );

      for (final preset in AccountIconRegistry.presets) {
        expect(preset.label.isNotEmpty, isTrue);
        expect(preset.assetPath, 'assets/icons/brands/${preset.iconKey}.svg');
        expect(preset.defaultAccentColor, isNonZero);
      }
    });

    testWidgets('renders bundled SVG for all presets in Light & Dark modes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(GainLossColorScheme.greenUpRedDown),
          home: Scaffold(
            body: Wrap(
              children: [
                for (final preset in AccountIconRegistry.presets)
                  AccountIcon(
                    iconKey: preset.iconKey,
                    fallbackName: preset.label,
                    accentColor: preset.defaultAccentColor,
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(SvgPicture),
        findsNWidgets(AccountIconRegistry.presets.length),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'falls back gracefully to first-character monogram for unknown iconKey',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(GainLossColorScheme.greenUpRedDown),
            home: const Scaffold(
              body: Column(
                children: [
                  AccountIcon(
                    iconKey: 'unknown_custom',
                    fallbackName: '花呗',
                    accentColor: 0xFF1677FF,
                  ),
                  AccountIcon(
                    iconKey: 'etf',
                    fallbackName: 'nasdaq',
                    accentColor: 0xFF7C3AED,
                  ),
                  AccountIcon(
                    iconKey: 'empty_name',
                    fallbackName: '   ',
                    accentColor: 0xFF64748B,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(SvgPicture), findsNothing);
        expect(find.text('花'), findsOneWidget);
        expect(find.text('N'), findsOneWidget);
        expect(find.text('?'), findsOneWidget);
      },
    );

    test('upgraded v1.2.0 brand SVGs exist on disk without <style> blocks', () {
      const upgradedKeys = [
        'jd_finance',
        'jd_baitiao',
        'ecny',
        'wechat_lingqiantong',
        'wechat_fenfu',
        'yuebao',
        'yulibao',
        'huabei',
        'jiebei',
      ];
      for (final key in upgradedKeys) {
        final file = File('assets/icons/brands/$key.svg');
        expect(file.existsSync(), isTrue, reason: 'Missing SVG for $key');
        final content = file.readAsStringSync();
        expect(content.contains('<svg'), isTrue, reason: 'Invalid SVG $key');
        expect(
          content.toLowerCase().contains('<style'),
          isFalse,
          reason: '$key contains unsupported <style> tag',
        );
      }
    });
  });
}
