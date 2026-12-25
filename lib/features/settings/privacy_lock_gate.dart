import 'dart:async';

import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

/// Platform channel syncing Android `FLAG_SECURE` and iOS background blur curtain.
const MethodChannel _privacyChannel = MethodChannel('com.clearasset.app/privacy');

Future<void> _setNativeSecureScreen(bool enabled) async {
  try {
    await _privacyChannel.invokeMethod<void>(
      'setSecureScreen',
      <String, Object>{'enabled': enabled},
    );
  } on MissingPluginException {
    // Expected in widget tests or platforms without the native channel.
  } on PlatformException {
    // Best-effort OS privacy hardening.
  }
}

/// Injectable local biometric / device-credential authenticator interface.
abstract interface class BiometricAuthenticator {
  Future<bool> isSupported();

  Future<bool> authenticate({required String reason});
}

/// Default [BiometricAuthenticator] backed by `local_auth` v3.
class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  LocalAuthBiometricAuthenticator({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;
  String? lastErrorMessage;

  @override
  Future<bool> isSupported() async {
    try {
      // Only check isDeviceSupported() — never fall back to canCheckBiometrics,
      // which returns true when biometric hardware exists even with zero
      // enrolled fingerprints/passcodes (causing permanent self-lockout).
      return await _localAuth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    lastErrorMessage = null;
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      lastErrorMessage = switch (e.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware =>
          '未检测到可用的设备锁屏密码或生物识别，请先在系统设置中开启',
        LocalAuthExceptionCode.temporaryLockout =>
          '失败次数过多，系统已临时锁定验证，请稍后再试',
        LocalAuthExceptionCode.biometricLockout =>
          '生物识别已锁定，请使用系统锁屏密码解锁',
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled =>
          null,
        _ => '身份验证未完成，请重试',
      };
      return false;
    } on Object {
      lastErrorMessage = '身份验证异常，请重试';
      return false;
    }
  }
}

/// Root privacy curtain and lifecycle gate.
///
/// - Invalidates [todayKeyProvider] on every `AppLifecycleState.resumed` and
///   automatically at local midnight while staying foregrounded.
/// - Syncs native `FLAG_SECURE` / iOS background blur curtain when
///   `biometricLockEnabled` or `hideAmountsOnLaunch` is enabled.
/// - When `biometricLockEnabled` is `true`, locks on cold start and covers the
///   entire UI with an accessible, focus-trapped frosted privacy shield on
///   `inactive`, `paused`, or `hidden`.
class PrivacyLockGate extends ConsumerStatefulWidget {
  const PrivacyLockGate({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  ConsumerState<PrivacyLockGate> createState() => _PrivacyLockGateState();
}

class _PrivacyLockGateState extends ConsumerState<PrivacyLockGate>
    with WidgetsBindingObserver {
  bool _initialLockChecked = false;
  bool _isLocked = false;
  bool _authenticating = false;
  bool _pausedDuringAuth = false;
  bool _autoAuthAttemptedForCurrentLock = false;
  bool _biometricEnabled = false;
  bool? _lastSecureScreenFlag;
  String? _authError;
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightRefresh();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    final delay = nextMidnight.difference(now);
    _midnightTimer = Timer(delay, () {
      if (!mounted) return;
      ref.invalidate(todayKeyProvider);
      _scheduleMidnightRefresh();
    });
  }

  void _syncNativeSecureScreen(bool enabled) {
    if (_lastSecureScreenFlag == enabled) return;
    _lastSecureScreenFlag = enabled;
    unawaited(_setNativeSecureScreen(enabled));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (!_biometricEnabled) return;
        FocusManager.instance.primaryFocus?.unfocus();
        if (_authenticating) {
          if (state == AppLifecycleState.paused ||
              state == AppLifecycleState.hidden) {
            _pausedDuringAuth = true;
          }
          return;
        }
        if (!_isLocked || _autoAuthAttemptedForCurrentLock) {
          setState(() {
            _isLocked = true;
            _autoAuthAttemptedForCurrentLock = false;
            _authError = null;
          });
        }
      case AppLifecycleState.resumed:
        _pausedDuringAuth = false;
        ref.invalidate(todayKeyProvider);
        _scheduleMidnightRefresh();
        if (_biometricEnabled &&
            _isLocked &&
            !_authenticating &&
            !_autoAuthAttemptedForCurrentLock) {
          _autoAuthAttemptedForCurrentLock = true;
          _triggerAuthenticate();
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  void _syncPreferences(AppPreferences prefs) {
    _biometricEnabled = prefs.biometricLockEnabled;
    _syncNativeSecureScreen(
      prefs.biometricLockEnabled || prefs.hideAmountsOnLaunch,
    );
    if (!_initialLockChecked) {
      _initialLockChecked = true;
      if (prefs.biometricLockEnabled) {
        _isLocked = true;
        _autoAuthAttemptedForCurrentLock = true;
        Future.microtask(_triggerAuthenticate);
      } else {
        _isLocked = false;
      }
      return;
    }

    if (!prefs.biometricLockEnabled && _isLocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _isLocked = false;
            _autoAuthAttemptedForCurrentLock = false;
            _authError = null;
          });
        }
      });
    }
  }

  Future<void> _triggerAuthenticate() async {
    if (_authenticating || !mounted || !_biometricEnabled) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _authenticating = true;
      _pausedDuringAuth = false;
      _authError = null;
    });

    final authenticator = ref.read(biometricAuthenticatorProvider);
    final authenticated = await authenticator.authenticate(
      reason: '验证身份以解锁净界 ClearAsset',
    );

    if (!mounted) return;
    final wasPausedDuringAuth = _pausedDuringAuth;
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    final isBackgrounded = lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.hidden;
    final errorMsg = authenticator is LocalAuthBiometricAuthenticator
        ? authenticator.lastErrorMessage
        : null;

    setState(() {
      _authenticating = false;
      _pausedDuringAuth = false;
      if (!_biometricEnabled) {
        _isLocked = false;
        _authError = null;
      } else if (authenticated && !wasPausedDuringAuth && !isBackgrounded) {
        _isLocked = false;
        _autoAuthAttemptedForCurrentLock = false;
        _authError = null;
      } else {
        _isLocked = true;
        _authError = errorMsg;
        if (authenticated && (wasPausedDuringAuth || isBackgrounded)) {
          _autoAuthAttemptedForCurrentLock = false;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppPreferences>>(appPreferencesProvider, (_, next) {
      final prefs = next.value;
      if (prefs != null) {
        _syncPreferences(prefs);
      }
    });

    final prefsAsync = ref.watch(appPreferencesProvider);
    final prefs = prefsAsync.value;
    if (prefs != null && !_initialLockChecked) {
      _syncPreferences(prefs);
    }

    if (prefs == null && prefsAsync.isLoading) {
      return Semantics(
        label: '正在加载隐私设置',
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
        ),
      );
    }

    // Hold curtain for 1 microtask if hideAmountsOnLaunch is active so real
    // balances never flash for a single frame on cold start.
    if (prefs != null &&
        prefs.hideAmountsOnLaunch &&
        !prefs.biometricLockEnabled &&
        !ref.watch(amountMaskedProvider) &&
        !_initialLockChecked) {
      return ColoredBox(color: Theme.of(context).scaffoldBackgroundColor);
    }

    final theme = Theme.of(context);
    return PopScope(
      canPop: !_isLocked,
      child: Stack(
        children: [
          ExcludeFocus(
            excluding: _isLocked,
            child: ExcludeSemantics(
              excluding: _isLocked,
              child: IgnorePointer(
                ignoring: _isLocked,
                child: Offstage(
                  offstage: _isLocked,
                  child: widget.child,
                ),
              ),
            ),
          ),
          if (_isLocked)
            Positioned.fill(
              key: const Key('privacy_lock_shield'),
              child: FocusScope(
                autofocus: true,
                child: Semantics(
                  scopesRoute: true,
                  explicitChildNodes: true,
                  child: ColoredBox(
                    color: theme.scaffoldBackgroundColor,
                    child: FrostedContainer(
                      borderRadius: BorderRadius.zero,
                      sigma: 24,
                      child: Material(
                        type: MaterialType.transparency,
                        child: SafeArea(
                          child: Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ExcludeSemantics(
                                    child: Container(
                                      width: 72,
                                      height: 72,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.12),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.lock_outline_rounded,
                                        size: 36,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Semantics(
                                    header: true,
                                    liveRegion: true,
                                    child: Text(
                                      '净界已锁定',
                                      style: theme.textTheme.titleLarge,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _authError ?? '请验证生物识别或设备锁屏密码以查看资产数据',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: _authError != null
                                          ? theme.colorScheme.error
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  FilledButton.icon(
                                    key: const Key('privacy_unlock_button'),
                                    autofocus: true,
                                    onPressed: _authenticating
                                        ? null
                                        : _triggerAuthenticate,
                                    icon: const Icon(Icons.fingerprint_rounded),
                                    label:
                                        Text(_authenticating ? '验证中...' : '点击解锁'),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
