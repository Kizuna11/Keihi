// The integration test harness: test account sign-in, waiting on the real app, PASS/FAIL records, timings and test mode.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keihi/firebase_options.dart';
import 'package:keihi/main.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/home_shell.dart';
import 'package:keihi/screens/scan/review_page.dart';
import 'package:keihi/services/app_lock.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/repo.dart';
import 'package:keihi/services/share_intake.dart';
import 'package:keihi/services/user_testing.dart';
import 'package:keihi/widgets/cold_start_intro.dart';
import 'package:keihi/widgets/floating_nav.dart';
import '../fixtures/fixtures.g.dart';

/// The dedicated test account, only ever from --dart-define (scripts/run_tests.ps1 passes it from a temporary file).
const testEmail = String.fromEnvironment('TEST_EMAIL');
const testPassword = String.fromEnvironment('TEST_PASSWORD');
bool get hasAccount => testEmail.isNotEmpty && testPassword.isNotEmpty;

/// Every store the tests create starts with this, so the clean-up only ever touches test data.
const kTestPrefix = 'ITEST';

late final IntegrationTestWidgetsFlutterBinding binding;

/// Whether Firebase can be reached; checked once before the first test.
bool online = false;

// ---------------------------------------------------------------------------------------------------------------
// Results: sent to the host at the end (test_driver/integration_test.dart writes the CSV files).

final _functional = <Map<String, String>>[];
final _performance = <Map<String, Object>>[];
final _meta = <String, String>{};

void _publish() => binding.reportData = {
      'functional': _functional,
      'performance': _performance,
      'meta': _meta,
    };

void record(String id, String name, String result, [String notes = '']) {
  _functional.removeWhere((r) => r['id'] == id);
  _functional.add({'id': id, 'name': name, 'result': result, 'notes': notes.replaceAll('\n', ' ')});
  _publish();
  // Also in the console, so a run can be followed live.
  debugPrint('[$result] $id $name${notes.isEmpty ? '' : ' - $notes'}');
}

/// Notes a case adds while it runs ("extracted RM 23.85", "fallback used"...).
class Notes {
  final _lines = <String>[];
  void add(String s) => _lines.add(s);
  @override
  String toString() => _lines.join('; ');
}

/// One functional case, named like the report ("F05 Upload from gallery"). [manual]: not run, with the reason.
/// [network]: skipped (and said so) when Firebase can't be reached.
void functional(String id, String name, Future<void> Function(WidgetTester t, Notes notes) body,
    {String? manual, bool network = true, bool account = true}) {
  testWidgets('$id $name', (t) async {
    if (manual != null) return record(id, name, 'MANUAL', manual);
    if (account && !hasAccount) return record(id, name, 'SKIP', 'TEST_EMAIL and TEST_PASSWORD not given');
    if (network && !online) return record(id, name, 'SKIP', 'network unreachable');
    final notes = Notes();
    try {
      await body(t, notes);
      record(id, name, 'PASS', '$notes');
    } catch (e) {
      record(id, name, 'FAIL', '${_firstLine(e)}${notes.toString().isEmpty ? '' : ' ($notes)'}');
      rethrow;
    } finally {
      await _leaveClean(t);
    }
  });
}

String _firstLine(Object e) {
  final s = e.toString().trim().split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => '$e');
  return s.length > 200 ? '${s.substring(0, 200)}...' : s;
}

/// Runs [action] 3 times and records the seconds of each run. [prepare] runs before each run and is not timed.
Future<void> timed(String action, Future<void> Function() run,
    {Future<void> Function()? prepare, Future<void> Function()? after, int runs = 3}) async {
  final seconds = <double>[];
  String error = '';
  for (var i = 0; i < runs; i++) {
    try {
      if (prepare != null) await prepare();
      final sw = Stopwatch()..start();
      await run();
      sw.stop();
      seconds.add(sw.elapsedMilliseconds / 1000);
      if (after != null) await after();
    } catch (e) {
      error = _firstLine(e);
      break;
    }
  }
  final avg = seconds.isEmpty ? null : seconds.reduce((a, b) => a + b) / seconds.length;
  _performance.removeWhere((r) => r['action'] == action);
  _performance.add({
    'action': action,
    'runs': [for (final s in seconds) s],
    'average': ?avg,
    'notes': error,
  });
  _publish();
  debugPrint('[TIME] $action: ${seconds.map((s) => s.toStringAsFixed(2)).join(', ')}${error.isEmpty ? '' : ' ($error)'}');
  if (error.isNotEmpty) throw TestFailure('$action: $error');
}

/// A timing that could not run (no account or no network): a row with no numbers and the reason.
void recordSkippedTiming(String action, String reason) {
  _performance.removeWhere((r) => r['action'] == action);
  _performance.add({'action': action, 'runs': <double>[], 'notes': 'SKIP: $reason'});
  _publish();
  debugPrint('[SKIP] $action - $reason');
}

// ---------------------------------------------------------------------------------------------------------------
// Test mode: nothing touches real data.

/// What the feedback screens "sent": kept here instead of the userTesting collection.
final sentFeedback = <Map<String, dynamic>>[];

/// The next images "Choose from gallery" returns (see [FixturePicker]).
final pickerQueue = <String>[];

/// Replaces the phone's photo picker: returns the next fixture in [pickerQueue] (null = the user cancelled).
class FixturePicker extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async =>
      pickerQueue.isEmpty ? null : XFile(pickerQueue.removeAt(0));
}

/// A fixture image (integration_test/fixtures/) written to a temporary file on the phone; its path.
Future<String> fixture(String name) async {
  final dir = await Directory.systemTemp.createTemp('keihi_fixture');
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(base64Decode(kFixtures[name]!));
  return f.path;
}

/// First thing in main(): the binding that runs the tests on the phone and carries the results to the host.
void initBinding() => binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

bool _started = false;

/// Once per run: what main() does before runApp, plus test mode, the network check and the test account.
Future<void> startOnce() async {
  if (_started) return;
  _started = true;
  if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await AppLock.instance.start();
  unawaited(setUpShareIntake());
  ImagePickerPlatform.instance = FixturePicker();
  // Feedback and the short test go to a list here, never to the research collection; tester state stays in memory.
  UserTesting.instance = UserTesting(store: DeviceStore.memory(), send: (d) async => sentFeedback.add(d), enabled: true);
  online = await _reachable();
  _meta['started'] = DateTime.now().toIso8601String();
  _meta['online'] = '$online';
  _meta['account'] = hasAccount ? 'given' : 'missing';
  _publish();
  if (hasAccount && online) {
    await signInTestAccount();
    await cleanUp();
  }
}

Future<bool> _reachable() async {
  try {
    final r = await InternetAddress.lookup('firestore.googleapis.com').timeout(const Duration(seconds: 5));
    return r.isNotEmpty;
  } catch (_) {
    return false;
  }
}

Future<void> signInTestAccount() async {
  if (FirebaseAuth.instance.currentUser?.email == testEmail) return;
  await FirebaseAuth.instance.signOut();
  try {
    await FirebaseAuth.instance.signInWithEmailAndPassword(email: testEmail, password: testPassword);
  } on FirebaseAuthException {
    // A new test account: made once, the same way the Register button does.
    await FirebaseAuth.instance.createUserWithEmailAndPassword(email: testEmail, password: testPassword);
  }
  await prepareProfile();
}

/// No first-run intro or privacy notice in the way (both are covered by widget tests).
Future<void> prepareProfile() =>
    Repo.saveProfile({'onboardingDone': true, 'privacyNoticeSeen': true}).timeout(const Duration(seconds: 15));

/// The profile as it was before the tests, to put budgets and the theme back afterwards.
Map<String, dynamic>? savedProfile;

Future<void> rememberProfile() async {
  savedProfile ??= await Repo.profile().first.timeout(const Duration(seconds: 15));
}

Future<void> restoreProfile() async {
  final p = savedProfile;
  if (p == null) return;
  await Repo.saveProfile({
    'monthlyBudget': p['monthlyBudget'] ?? 0,
    'categoryBudgets': p['categoryBudgets'] ?? <String, dynamic>{},
    'themeMode': p['themeMode'] ?? 'system',
    'budgetAlertsDismissed': p['budgetAlertsDismissed'] ?? <String, dynamic>{},
  });
}

/// Deletes what the tests saved on the test account: transactions and learned stores named ITEST...
Future<void> cleanUp() async {
  if (FirebaseAuth.instance.currentUser == null) return;
  try {
    for (final t in await testTxns()) {
      await Repo.remove(t.id!).timeout(const Duration(seconds: 10));
    }
    final stores = await Repo.storeMemories().timeout(const Duration(seconds: 10));
    for (final e in stores.entries) {
      if (e.value.from.toUpperCase().contains(kTestPrefix) || e.value.to.toUpperCase().contains(kTestPrefix)) {
        await Repo.forgetStore(e.key).timeout(const Duration(seconds: 10));
      }
    }
  } catch (e) {
    debugPrint('Clean-up: $e');
  }
}

/// The test account's transactions made by the tests.
Future<List<Txn>> testTxns() async => [
      for (final t in await Repo.txns().first.timeout(const Duration(seconds: 15)))
        if (t.store.toUpperCase().contains(kTestPrefix)) t,
    ];

Future<List<Txn>> allTxns() => Repo.txns().first.timeout(const Duration(seconds: 15));

// ---------------------------------------------------------------------------------------------------------------
// Driving the app.

/// Starts the app the way main() does (Firebase is already up) and waits for the Ledger, or the login screen.
Future<void> launch(WidgetTester t, {bool signedIn = true}) async {
  if (signedIn) await signInTestAccount();
  ColdStartIntro.reset();
  await t.pumpWidget(const KeihiApp());
  if (signedIn) {
    await waitFor(t, find.byType(HomeShell));
    await waitFor(t, navTab('Ledger'));
  }
  await settle(t, ColdStartIntro.maximum); // the cold-start intro leaves by itself within 1.5 s
}

/// After each case: back to an empty screen, the network on, the lock off and no fixture left in the queue.
Future<void> _leaveClean(WidgetTester t) async {
  pickerQueue.clear();
  pendingShare.value = null;
  AppLock.instance.locked.value = false;
  try {
    await FirebaseFirestore.instance.enableNetwork();
  } catch (_) {}
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 300));
}

/// Pumps frames until [finder] finds something, for at most [timeout].
Future<void> waitFor(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out after ${timeout.inSeconds} s waiting for ${finder.describeMatch(Plurality.one)}');
}

/// Waits for the first of [finders] to appear; returns its index.
Future<int> waitForAny(WidgetTester t, List<Finder> finders, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < finders.length; i++) {
      if (finders[i].evaluate().isNotEmpty) return i;
    }
  }
  throw TestFailure('Timed out after ${timeout.inSeconds} s waiting for one of: '
      '${finders.map((f) => f.describeMatch(Plurality.one)).join(', ')}');
}

Future<void> waitGone(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (finder.evaluate().isEmpty) return;
    await t.pump(const Duration(milliseconds: 100));
  }
  throw TestFailure('Still showing after ${timeout.inSeconds} s: ${finder.describeMatch(Plurality.one)}');
}

/// Lets animations and short timers run (the app's looping animations never "settle").
Future<void> settle(WidgetTester t, [Duration d = const Duration(milliseconds: 700)]) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Waits for [finder], scrolls it into view and taps it.
Future<void> tapOn(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
  await waitFor(t, finder, timeout: timeout);
  await t.ensureVisible(finder.first);
  await t.pump(const Duration(milliseconds: 200));
  await t.tap(finder.first, warnIfMissed: false);
  await settle(t, const Duration(milliseconds: 400));
}

/// Scrolls the page list inside [within] (by default the review screen) until [finder] is built and visible.
Future<void> scrollTo(WidgetTester t, Finder finder, {Finder? within, double step = 250}) async {
  if (finder.evaluate().isEmpty) {
    // The page's own vertical list, not the small scrollables inside text fields.
    final list = find.descendant(
        of: within ?? find.byType(ReviewPage),
        matching: find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical));
    await t.scrollUntilVisible(finder, step, scrollable: list.first, maxScrolls: 60);
  }
  await t.ensureVisible(finder.first);
  await settle(t, const Duration(milliseconds: 300));
}

/// A tab of the floating navigation: Ledger, Scan or Profile.
Finder navTab(String label) => find.descendant(of: find.byType(FloatingNav), matching: find.text(label));

Future<void> openTab(WidgetTester t, String label) => tapOn(t, navTab(label));

/// A navigator context inside the running app, to open a page the way the app does (openPage).
BuildContext appContext(WidgetTester t) => t.element(find.byType(HomeShell));

/// Types into the TextField whose label (or hint) is [label].
Future<void> typeInto(WidgetTester t, String label, String text) async {
  final field = find.ancestor(of: find.text(label), matching: find.byType(TextField));
  await waitFor(t, field);
  await t.ensureVisible(field.first);
  await t.enterText(field.first, text);
  await t.pump(const Duration(milliseconds: 200));
}

/// Case-insensitive "contains" finder (store names are shown in title case).
Finder textLike(String s) => find.textContaining(RegExp(RegExp.escape(s), caseSensitive: false), findRichText: true);
