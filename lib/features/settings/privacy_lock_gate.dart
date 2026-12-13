import 'package:clear_asset/core/widgets/frosted_container.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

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

  @override
  Future<bool> isSupported() async {
    try {
      if (await _localAuth.isDeviceSupported()) {
        return true;
      }
      return await _localAuth.canCheckBiometrics;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      return false;
    }
  }
}

/// Root privacy curtain and lifecycle gate.
///
/// - Invalidates [todayKeyProvider] on every `AppLifecycleState.resumed` so
///   crossing midnight automatically refreshes `今天`.
/// - When `biometricLockEnabled` is `true`, locks on cold start and immediately
///   covers the entire UI with a frosted privacy shield on `inactive`,
///   `paused`, or `hidden` to prevent app-switcher balance leaks.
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (!_biometricEnabled) return;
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
          });
        }
      case AppLifecycleState.resumed:
        _pausedDuringAuth = false;
        ref.invalidate(todayKeyProvider);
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
          });
        }
      });
    }
  }

  Future<void> _triggerAuthenticate() async {
    if (_authenticating || !mounted || !_biometricEnabled) return;
    setState(() {
      _authenticating = true;
      _pausedDuringAuth = false;
    });

    final authenticated =
        await ref.read(biometricAuthenticatorProvider).authenticate(
              reason: '验证身份以解锁净界 ClearAsset',
            );

    if (!mounted) return;
    final wasPausedDuringAuth = _pausedDuringAuth;
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    final isBackgrounded = lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.hidden;
    setState(() {
      _authenticating = false;
      _pausedDuringAuth = false;
      if (!_biometricEnabled) {
        _isLocked = false;
      } else if (authenticated && !wasPausedDuringAuth && !isBackgrounded) {
        _isLocked = false;
        _autoAuthAttemptedForCurrentLock = false;
      } else {
        _isLocked = true;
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
        if (mounted) {
          setState(() {});
        }
      }
    });

    final prefsAsync = ref.watch(appPreferencesProvider);
    final prefs = prefsAsync.value;
    if (prefs != null && !_initialLockChecked) {
      _syncPreferences(prefs);
    }

    if (prefs == null && prefsAsync.isLoading) {
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
      );
    }

    final theme = Theme.of(context);
    return Stack(
      children: [
        ExcludeSemantics(
          excluding: _isLocked,
          child: IgnorePointer(
            ignoring: _isLocked,
            child: widget.child,
          ),
        ),
        if (_isLocked)
          Positioned.fill(
            key: const Key('privacy_lock_shield'),
            child: FrostedContainer(
              borderRadius: BorderRadius.zero,
              sigma: 24,
              child: Material(
                type: MaterialType.transparency,
                child: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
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
                          const SizedBox(height: 20),
                          Text(
                            '净界已锁定',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '请验证生物识别或设备锁屏密码以查看资产数据',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            key: const Key('privacy_unlock_button'),
                            onPressed:
                                _authenticating ? null : _triggerAuthenticate,
                            icon: const Icon(Icons.fingerprint_rounded),
                            label: Text(_authenticating ? '验证中...' : '点击解锁'),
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
      ],
    );
  }
}
