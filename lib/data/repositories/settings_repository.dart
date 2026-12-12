import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:material_ui/material_ui.dart';

/// User-facing application preferences persisted in SQLite `app_settings`.
final class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.gainLossScheme = GainLossColorScheme.greenUpRedDown,
    this.hideAmountsOnLaunch = false,
    this.biometricLockEnabled = false,
  });

  final ThemeMode themeMode;
  final GainLossColorScheme gainLossScheme;
  final bool hideAmountsOnLaunch;
  final bool biometricLockEnabled;

  AppPreferences copyWith({
    ThemeMode? themeMode,
    GainLossColorScheme? gainLossScheme,
    bool? hideAmountsOnLaunch,
    bool? biometricLockEnabled,
  }) {
    return AppPreferences(
      themeMode: themeMode ?? this.themeMode,
      gainLossScheme: gainLossScheme ?? this.gainLossScheme,
      hideAmountsOnLaunch: hideAmountsOnLaunch ?? this.hideAmountsOnLaunch,
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppPreferences &&
        other.themeMode == themeMode &&
        other.gainLossScheme == gainLossScheme &&
        other.hideAmountsOnLaunch == hideAmountsOnLaunch &&
        other.biometricLockEnabled == biometricLockEnabled;
  }

  @override
  int get hashCode => Object.hash(
        themeMode,
        gainLossScheme,
        hideAmountsOnLaunch,
        biometricLockEnabled,
      );

  @override
  String toString() =>
      'AppPreferences(themeMode: $themeMode, gainLossScheme: $gainLossScheme, '
      'hideAmountsOnLaunch: $hideAmountsOnLaunch, '
      'biometricLockEnabled: $biometricLockEnabled)';
}

/// Repository persisting theme, color semantics, and privacy preferences.
class SettingsRepository {
  SettingsRepository(this._db);

  static const String _keyThemeMode = 'theme_mode';
  static const String _keyGainLossScheme = 'gain_loss_scheme';
  static const String _keyHideAmountsOnLaunch = 'hide_amounts_on_launch';
  static const String _keyBiometricLockEnabled = 'biometric_lock_enabled';

  static const List<String> _preferenceKeys = [
    _keyThemeMode,
    _keyGainLossScheme,
    _keyHideAmountsOnLaunch,
    _keyBiometricLockEnabled,
  ];

  final AppDatabase _db;

  Stream<AppPreferences> watchPreferences() {
    return (_db.select(_db.appSettings)
          ..where((t) => t.key.isIn(_preferenceKeys)))
        .watch()
        .map(_decodePreferences);
  }

  Future<AppPreferences> getPreferences() async {
    final rows = await (_db.select(_db.appSettings)
          ..where((t) => t.key.isIn(_preferenceKeys)))
        .get();
    return _decodePreferences(rows);
  }

  Future<void> updatePreferences(AppPreferences prefs) async {
    await _db.transaction(() async {
      await _upsertSetting(_keyThemeMode, _encodeThemeMode(prefs.themeMode));
      await _upsertSetting(
        _keyGainLossScheme,
        prefs.gainLossScheme.storageValue,
      );
      await _upsertSetting(
        _keyHideAmountsOnLaunch,
        prefs.hideAmountsOnLaunch.toString(),
      );
      await _upsertSetting(
        _keyBiometricLockEnabled,
        prefs.biometricLockEnabled.toString(),
      );
    });
  }

  AppPreferences _decodePreferences(List<AppSettingRow> rows) {
    final map = <String, String>{for (final row in rows) row.key: row.value};

    final rawScheme = map[_keyGainLossScheme];
    GainLossColorScheme gainLossScheme = GainLossColorScheme.greenUpRedDown;
    if (rawScheme != null) {
      try {
        gainLossScheme = GainLossColorScheme.fromStorage(rawScheme);
      } on ArgumentError {
        gainLossScheme = GainLossColorScheme.greenUpRedDown;
      }
    }

    return AppPreferences(
      themeMode: _decodeThemeMode(map[_keyThemeMode]),
      gainLossScheme: gainLossScheme,
      hideAmountsOnLaunch: map[_keyHideAmountsOnLaunch] == 'true',
      biometricLockEnabled: map[_keyBiometricLockEnabled] == 'true',
    );
  }

  static String _encodeThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
    };
  }

  static ThemeMode _decodeThemeMode(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> _upsertSetting(String key, String value) {
    return _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }
}
