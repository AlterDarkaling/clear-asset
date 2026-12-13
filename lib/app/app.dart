import 'package:clear_asset/app/navigation_shell.dart';
import 'package:clear_asset/core/theme/app_theme.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/features/analytics/analytics_screen.dart';
import 'package:clear_asset/features/assets/assets_home_screen.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/privacy_lock_gate.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:clear_asset/features/settings/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Root ClearAsset application widget wiring theme, gain/loss semantics,
/// initial privacy masking, [PrivacyLockGate], and [NavigationShell].
class ClearAssetApp extends ConsumerStatefulWidget {
  const ClearAssetApp({super.key});

  @override
  ConsumerState<ClearAssetApp> createState() => _ClearAssetAppState();
}

class _ClearAssetAppState extends ConsumerState<ClearAssetApp> {
  bool _initializedMask = false;

  void _maybeInitMask(AppPreferences prefs) {
    if (_initializedMask) return;
    _initializedMask = true;
    if (prefs.hideAmountsOnLaunch) {
      Future.microtask(() {
        if (mounted) {
          ref.read(amountMaskedProvider.notifier).setMasked(true);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppPreferences>>(appPreferencesProvider, (_, next) {
      final prefs = next.value;
      if (prefs != null) {
        _maybeInitMask(prefs);
      }
    });

    final prefsAsync = ref.watch(appPreferencesProvider);
    final prefs = prefsAsync.value ?? const AppPreferences();
    if (prefsAsync.hasValue) {
      _maybeInitMask(prefs);
    }

    return MaterialApp(
      title: '净界 ClearAsset',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(prefs.gainLossScheme),
      darkTheme: AppTheme.dark(prefs.gainLossScheme),
      themeMode: prefs.themeMode,
      builder: (context, child) => PrivacyLockGate(
        child: child ?? const SizedBox.shrink(),
      ),
      home: const NavigationShell(
        assetsPage: AssetsHomeScreen(),
        analyticsPage: AnalyticsScreen(),
        settingsPage: SettingsScreen(),
      ),
    );
  }
}
