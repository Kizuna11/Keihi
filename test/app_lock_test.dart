// Tests for the app lock: off by default, cold start, 30 s away, no lock for Keihi's own camera or picker, unlock success / failure / cancel, no biometrics, the lock screen and the Settings switch.
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/profile/app_lock_row.dart';
import 'package:keihi/services/app_lock.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/lock_screen.dart';

class _FakeAuth implements LockAuth {
  bool biometrics = true;
  final answers = <Object>[]; // true / false / LockAuthError, used in order; empty = true
  int asked = 0;

  @override
  Future<bool> hasBiometrics() async => biometrics;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    final a = answers.isEmpty ? true : answers.removeAt(0);
    if (a is LockAuthError) throw LockAuthException(a);
    return a as bool;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeAuth auth;
  late DeviceStore store;
  late DateTime now;
  late AppLock lock;

  setUp(() {
    auth = _FakeAuth();
    store = DeviceStore.memory();
    now = DateTime(2026, 12, 8, 10);
    lock = AppLock(auth: auth, store: store, clock: () => now);
  });

  test('off by default: nothing locks, even after a long time away', () async {
    await lock.start();
    expect(lock.enabled.value, isFalse);
    expect(lock.locked.value, isFalse);
    lock.wentAway();
    now = now.add(const Duration(hours: 1));
    lock.cameBack();
    expect(lock.locked.value, isFalse);
  });

  test('when on: a cold start is locked; the setting is kept in the file on this phone', () async {
    final file = File('${Directory.systemTemp.createTempSync('keihi_lock').path}/s.json');
    await AppLock(auth: auth, store: DeviceStore.at(file)).setEnabled(true);
    final again = AppLock(auth: auth, store: DeviceStore.at(file)); // the next start of the app
    await again.start();
    expect(again.locked.value, isTrue);
  });

  test('locks after 30 s in the background, not before', () async {
    await lock.setEnabled(true);
    lock.wentAway();
    now = now.add(const Duration(seconds: 29));
    lock.cameBack();
    expect(lock.locked.value, isFalse);
    lock.wentAway();
    now = now.add(const Duration(seconds: 30));
    lock.cameBack();
    expect(lock.locked.value, isTrue);
  });

  test("never locks while Keihi's own camera, gallery, file picker or share sheet is open", () async {
    await lock.setEnabled(true);
    final picker = Completer<String>();
    final result = lock.outside(() => picker.future); // e.g. the document scanner
    lock.wentAway();
    now = now.add(const Duration(minutes: 5)); // a slow scan
    lock.cameBack();
    expect(lock.locked.value, isFalse, reason: 'the scan goes on, never interrupted');
    picker.complete('photo.jpg');
    expect(await result, 'photo.jpg');
    // Afterwards, leaving the app locks it again as usual.
    lock.wentAway();
    now = now.add(const Duration(seconds: 31));
    lock.cameBack();
    expect(lock.locked.value, isTrue);
  });

  test('an error in the picker still ends the "outside" time', () async {
    await lock.setEnabled(true);
    await expectLater(lock.outside<void>(() async => throw StateError('picker')), throwsStateError);
    lock.wentAway();
    now = now.add(const Duration(minutes: 1));
    lock.cameBack();
    expect(lock.locked.value, isTrue);
  });

  test('unlock: a failure and a cancel keep it locked; a success opens it', () async {
    await lock.setEnabled(true);
    lock.locked.value = true;
    auth.answers.addAll([false, LockAuthError.cancelled, LockAuthError.lockedOut, true]);
    expect(await lock.unlock(), LockResult.failed);
    expect(lock.locked.value, isTrue);
    expect(await lock.unlock(), LockResult.cancelled);
    expect(lock.locked.value, isTrue);
    expect(await lock.unlock(), LockResult.lockedOut);
    expect(lock.locked.value, isTrue);
    expect(await lock.unlock(), LockResult.ok);
    expect(lock.locked.value, isFalse);
    expect(lockMessage(LockResult.failed), isNotNull);
    expect(lockMessage(LockResult.ok), isNull);
  });

  test('the unlock prompt itself (the PIN screen) does not lock again', () async {
    await lock.setEnabled(true);
    lock.locked.value = true;
    final slow = _SlowAuth();
    final l = AppLock(auth: slow, store: store, clock: () => now)..enabled.value = true;
    l.locked.value = true;
    final r = l.unlock();
    l.wentAway(); // the PIN screen is another activity
    now = now.add(const Duration(minutes: 1));
    l.cameBack();
    slow.done.complete(true);
    expect(await r, LockResult.ok);
    expect(l.locked.value, isFalse);
  });

  test('a phone with no PIN, fingerprint or face any more: the lock turns itself off instead of shutting you out',
      () async {
    await lock.setEnabled(true);
    lock.locked.value = true;
    auth.answers.add(LockAuthError.noCredentials);
    expect(await lock.unlock(), LockResult.noBiometrics);
    expect(lock.locked.value, isFalse);
    expect(lock.enabled.value, isFalse);
    expect(await store.get<bool>(AppLock.kKey), isNull);
  });

  test('turning on needs a fingerprint or face and one check; without one it stays off', () async {
    auth.biometrics = false;
    expect(await lock.turnOn(), LockResult.noBiometrics);
    expect(lock.enabled.value, isFalse);
    expect(auth.asked, 0);
    auth.biometrics = true;
    auth.answers.add(LockAuthError.cancelled);
    expect(await lock.turnOn(), LockResult.cancelled);
    expect(lock.enabled.value, isFalse);
    expect(await lock.turnOn(), LockResult.ok);
    expect(lock.enabled.value, isTrue);
    expect(await store.get<bool>(AppLock.kKey), isTrue);
    await lock.turnOff();
    expect(await store.get<bool>(AppLock.kKey), isNull);
  });

  test('the back button does nothing while locked', () async {
    expect(await lock.didPopRoute(), isFalse);
    lock.locked.value = true;
    expect(await lock.didPopRoute(), isTrue);
  });

  Widget app(Widget child, {Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, b),
        builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
            child: AppLockGate(lock: lock, child: w!)),
        home: child,
      );

  testWidgets('the lock screen covers the app, which keeps its state underneath; cancel, then Unlock', (t) async {
    await lock.setEnabled(true);
    auth.answers.addAll([LockAuthError.cancelled, true]);
    await t.pumpWidget(app(const _Counter()));
    await t.tap(find.text('Add'));
    await t.pump();
    expect(find.text('1'), findsOneWidget);

    lock.locked.value = true;
    await t.pumpAndSettle();
    expect(find.text('Keihi is locked'), findsOneWidget);
    expect(find.text('Keihi stays locked. Tap Unlock to try again.'), findsOneWidget, reason: 'the first prompt was cancelled');
    await t.tap(find.text('Add'), warnIfMissed: false);
    await t.pump();
    expect(find.text('1'), findsOneWidget, reason: 'the app under the lock takes no taps');

    await t.tap(find.text('Unlock'));
    await t.pumpAndSettle();
    expect(find.text('Keihi is locked'), findsNothing);
    expect(find.text('1'), findsOneWidget, reason: 'nothing was lost');
  });

  for (final b in Brightness.values) {
    testWidgets('lock screen, ${b.name}, largest text: no overflow, 48 dp button', (t) async {
      auth.answers.add(LockAuthError.cancelled);
      lock.locked.value = true;
      await t.pumpWidget(app(const SizedBox(), b: b, scale: 2));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(find.widgetWithText(FilledButton, 'Unlock')).height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets('Settings switch: no fingerprint or face explains why and stays off', (t) async {
    auth.biometrics = false;
    await t.pumpWidget(app(Scaffold(body: AppLockRow(lock: lock))));
    expect(find.text('Require fingerprint or face to open Keihi. On this phone only.'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.text('No fingerprint or face on this phone'), findsOneWidget);
    expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    expect(lock.enabled.value, isFalse);
  });

  testWidgets('Settings switch: on after one check, then off', (t) async {
    await t.pumpWidget(app(Scaffold(body: AppLockRow(lock: lock))));
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(lock.enabled.value, isTrue);
    expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(lock.enabled.value, isFalse);
  });
}

class _SlowAuth implements LockAuth {
  final done = Completer<bool>();
  @override
  Future<bool> hasBiometrics() async => true;
  @override
  Future<bool> authenticate(String reason) => done.future;
}

class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int n = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          Text('$n'),
          TextButton(onPressed: () => setState(() => n++), child: const Text('Add')),
        ]),
      );
}
