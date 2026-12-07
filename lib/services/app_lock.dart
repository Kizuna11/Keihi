// App lock (Settings > Data and privacy): fingerprint, face or the phone's PIN to open Keihi; locks after 30 s away, never for Keihi's own camera, gallery, file picker or share sheet.
import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'device_store.dart';

/// What the lock needs from local_auth; tests pass a fake.
abstract class LockAuth {
  /// True when fingerprint or face is set up on this phone.
  Future<bool> hasBiometrics();

  /// Fingerprint or face, with the phone's PIN, pattern or password as the fallback. Throws [LockAuthError].
  Future<bool> authenticate(String reason);
}

enum LockAuthError { cancelled, lockedOut, noCredentials, other }

class LockAuthException implements Exception {
  final LockAuthError error;
  const LockAuthException(this.error);
}

/// The result of an unlock attempt or of turning the lock on.
enum LockResult { ok, failed, cancelled, lockedOut, noBiometrics }

/// What the lock screen says after an attempt (null for a success).
String? lockMessage(LockResult r) => switch (r) {
      LockResult.ok => null,
      LockResult.failed => "That didn't match. Try again.",
      LockResult.cancelled => 'Keihi stays locked. Tap Unlock to try again.',
      LockResult.lockedOut => 'Too many tries. Wait a moment, or unlock with your phone PIN.',
      LockResult.noBiometrics => 'Set up a fingerprint or face in your phone settings first.',
    };

class AppLock with WidgetsBindingObserver {
  AppLock({LockAuth? auth, DeviceStore? store, DateTime Function()? clock})
      : _auth = auth ?? LocalAuthBackend(),
        _store = store ?? DeviceStore.instance,
        _clock = clock ?? DateTime.now;
  final LockAuth _auth;
  final DeviceStore _store;
  final DateTime Function() _clock;

  static AppLock instance = AppLock();

  /// Stored in the device-only store: the setting belongs to this phone, not the account.
  static const kKey = 'appLock';
  static const kLockAfter = Duration(seconds: 30);

  /// True while the lock screen covers the app. The app keeps running under it, so a scan is never interrupted.
  final locked = ValueNotifier(false);
  final enabled = ValueNotifier(false);

  int _outside = 0; // Keihi's own camera, gallery, picker or share sheet is open
  DateTime? _awaySince;
  bool _awayForPicker = false;

  /// Before runApp: reads the setting, locks at once when it is on (a cold start), and watches the app going to
  /// the background. Registered first, so the back button can't reach the screens under the lock.
  Future<void> start() async {
    enabled.value = await _store.get<bool>(kKey) == true;
    locked.value = enabled.value;
    WidgetsBinding.instance.addObserver(this);
  }

  /// Runs [action] (the camera, the gallery, a file picker, the share sheet, the unlock prompt itself) without
  /// locking when Keihi goes to the background for it.
  Future<T> outside<T>(Future<T> Function() action) async {
    _outside++;
    try {
      return await action();
    } finally {
      _outside--;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        wentAway();
      case AppLifecycleState.resumed:
        cameBack();
      default:
    }
  }

  /// The app left the screen (home button, another app, the phone locked...).
  @visibleForTesting
  void wentAway() {
    if (_awaySince != null) return;
    _awaySince = _clock();
    _awayForPicker = _outside > 0;
  }

  /// The app is back: locks when it was away for 30 s or more, unless that was for Keihi's own picker.
  @visibleForTesting
  void cameBack() {
    final since = _awaySince;
    _awaySince = null;
    if (since == null || !enabled.value || _awayForPicker || _outside > 0) return;
    if (_clock().difference(since) >= kLockAfter) locked.value = true;
  }

  @override
  Future<bool> didPopRoute() async => locked.value; // back does nothing on the lock screen

  bool _busy = false;

  Future<LockResult> _ask(String reason) async {
    if (_busy) return LockResult.cancelled;
    _busy = true;
    try {
      // The PIN screen is another activity: Keihi goes to the background for it, and must not lock again.
      return await outside(() => _auth.authenticate(reason)) ? LockResult.ok : LockResult.failed;
    } on LockAuthException catch (e) {
      return switch (e.error) {
        LockAuthError.cancelled => LockResult.cancelled,
        LockAuthError.lockedOut => LockResult.lockedOut,
        LockAuthError.noCredentials => LockResult.noBiometrics,
        LockAuthError.other => LockResult.failed,
      };
    } catch (_) {
      return LockResult.failed;
    } finally {
      _busy = false;
    }
  }

  /// On the lock screen. If the phone no longer has any fingerprint, face or PIN, the lock can't be passed, so
  /// it is turned off rather than shutting the user out.
  Future<LockResult> unlock() async {
    final r = await _ask('Unlock Keihi');
    if (r == LockResult.ok) locked.value = false;
    if (r == LockResult.noBiometrics) {
      await setEnabled(false);
      locked.value = false;
    }
    return r;
  }

  /// The Settings switch. Turning it on needs a fingerprint or face set up, and one successful check.
  Future<LockResult> turnOn() async {
    if (!await _hasBiometrics()) return LockResult.noBiometrics;
    final r = await _ask('Confirm it is you to turn on the app lock');
    if (r == LockResult.ok) await setEnabled(true);
    return r;
  }

  Future<void> turnOff() => setEnabled(false);

  Future<bool> _hasBiometrics() async {
    try {
      return await _auth.hasBiometrics();
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  Future<void> setEnabled(bool on) async {
    enabled.value = on;
    await _store.set(kKey, on ? true : null);
  }
}

/// The real local_auth plugin.
class LocalAuthBackend implements LockAuth {
  final _auth = LocalAuthentication();

  @override
  Future<bool> hasBiometrics() async =>
      await _auth.isDeviceSupported() && (await _auth.getAvailableBiometrics()).isNotEmpty;

  @override
  Future<bool> authenticate(String reason) async {
    try {
      // Not biometric only: the phone's PIN, pattern or password works too.
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } on LocalAuthException catch (e) {
      throw LockAuthException(switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.authInProgress =>
          LockAuthError.cancelled,
        LocalAuthExceptionCode.temporaryLockout || LocalAuthExceptionCode.biometricLockout => LockAuthError.lockedOut,
        LocalAuthExceptionCode.noCredentialsSet => LockAuthError.noCredentials,
        _ => LockAuthError.other,
      });
    }
  }
}
