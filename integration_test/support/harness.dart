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

/// Only these cases run when given (--dart-define=CASES=F01,F07,P2; scripts/run_tests.ps1 -Cases F01,F07,P2).
const kCases = String.fromEnvironment('CASES');
final _selected = {for (final c in kCases.split(',')) if (c.trim().isNotEmpty) c.trim().toUpperCase()};

/// Whether case [id] ("F07", "P2") is part of this run.
bool selected(String id) => _selected.isEmpty || _selected.contains(id.toUpperCase());

/// The integration test binding leaves the keyboard to the phone (registerTestTextInput is false), so
/// WidgetTester.enterText would type into nothing (in profile mode silently). This puts the test keyboard in
/// place for the test; it has to happen before the app's text fields connect, so at the start of every test.
void useTestKeyboard(WidgetTester t) {
  if (!t.testTextInput.isRegistered) t.testTextInput.register();
}

/// One functional case, named like the report ("F05 Upload from gallery"). [manual]: not run, with the reason.
/// [network]: skipped (and said so) when Firebase can't be reached.
void functional(String id, String name, Future<void> Function(WidgetTester t, Notes notes) body,
    {String? manual, bool network = true, bool account = true}) {
  testWidgets('$id $name', skip: !selected(id), (t) async {
    if (manual != null) return record(id, name, 'MANUAL', manual);
    if (account && !hasAccount) return record(id, name, 'SKIP', 'TEST_EMAIL and TEST_PASSWORD not given');
    if (network && !online) return record(id, name, 'SKIP', 'network unreachable');
    if (account && accountProblem != null) {
      return record(id, name, 'FAIL', 'not run: the test account could not sign in ($accountProblem)');
    }
    useTestKeyboard(t);
    final notes = Notes();
    try {
      await body(t, notes);
      record(id, name, 'PASS', '$notes');
    } catch (e, st) {
      record(id, name, 'FAIL', '${_firstLine(e)}${_where(st)}${notes.toString().isEmpty ? '' : ' ($notes)'}');
      rethrow;
    } finally {
      await _leaveClean(t);
    }
  });
}

/// One timing test ("P2 save a receipt"). Skipped, with a row saying why, without an account or network.
void performance(String id, String action, Future<void> Function(WidgetTester t) body) {
  testWidgets('$id $action', skip: !selected(id), (t) async {
    if (!hasAccount || !online) {
      return recordSkippedTiming(action, !hasAccount ? 'TEST_EMAIL and TEST_PASSWORD not given' : 'network unreachable');
    }
    if (accountProblem != null) {
      recordSkippedTiming(action, 'not run: the test account could not sign in ($accountProblem)');
      throw TestFailure('the test account could not sign in: $accountProblem');
    }
    useTestKeyboard(t);
    try {
      await body(t);
    } finally {
      await _leaveClean(t);
    }
  });
}

String _firstLine(Object e) {
  final s = e.toString().trim().split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => '$e');
  return s.length > 200 ? '${s.substring(0, 200)}...' : s;
}

/// " at app_test.dart:123": where in the test code it failed (the error text alone, like "Bad state: No element",
/// doesn't say).
String _where(StackTrace st) {
  final frames = st.toString().split('\n');
  for (final f in frames) {
    final m = RegExp(r'integration_test/((?:support/)?[a-z_]+\.dart):(\d+)').firstMatch(f);
    if (m != null && !f.contains('harness.dart')) return ' at ${m[1]}:${m[2]}';
  }
  for (final f in frames) {
    final m = RegExp(r'integration_test/((?:support/)?[a-z_]+\.dart):(\d+)').firstMatch(f);
    if (m != null) return ' at ${m[1]}:${m[2]}';
  }
  return '';
}

/// Times [run] until it has [runs] clean runs (at most [runs] + 2 tries) and records them. Each number in the
/// CSV is one clean run; a failed try records no number, only a note, and [recover] (by default nothing) puts the
/// app back before the next try. The average is written only with all [runs] clean runs. [prepare] and [after]
/// are not timed. [note] says what is measured, when the action name alone could mislead.
Future<void> timed(String action, Future<void> Function() run,
    {Future<void> Function()? prepare,
    Future<void> Function()? after,
    Future<void> Function()? recover,
    String note = '',
    int runs = 3}) async {
  final seconds = <double>[];
  final failures = <String>[];
  for (var attempt = 1; seconds.length < runs && attempt <= runs + 2; attempt++) {
    try {
      if (prepare != null) await prepare();
      final sw = Stopwatch()..start();
      await run();
      sw.stop();
      final s = sw.elapsedMilliseconds / 1000;
      if (after != null) await after(); // a run only counts once the app is back where the next run starts
      seconds.add(s);
    } catch (e, st) {
      failures.add('try $attempt failed: ${_firstLine(e)}${_where(st)}');
      if (recover != null) {
        try {
          await recover();
        } catch (_) {}
      }
    }
  }
  final complete = seconds.length == runs;
  final notes = [if (note.isNotEmpty) note, ...failures].join('; ');
  _performance.removeWhere((r) => r['action'] == action);
  _performance.add({
    'action': action,
    'runs': [for (final s in seconds) s],
    if (complete) 'average': seconds.reduce((a, b) => a + b) / runs,
    'notes': notes,
  });
  _publish();
  debugPrint('[TIME] $action: ${seconds.map((s) => s.toStringAsFixed(2)).join(', ')}${notes.isEmpty ? '' : ' ($notes)'}');
  if (!complete) throw TestFailure('$action: only ${seconds.length} of $runs clean runs. $notes');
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
    try {
      await signInTestAccount();
      await cleanUp();
    } catch (e) {
      // Without this the cases would not run at all and the run would still look green: say it in every row.
      accountProblem = _firstLine(e);
      _meta['account'] = 'sign-in failed: $accountProblem';
      _publish();
    }
  }
}

/// Why the test account could not sign in (wrong password, no such account...), or null when it did.
String? accountProblem;

/// The test account is given, signed in and the network is there.
bool get accountReady => hasAccount && online && accountProblem == null;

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

/// Scrolls the page list inside [within] (by default the review screen, else the top page) until [finder] is
/// built and in view. It looks down to the end first, then back up, since the target can be on either side of
/// what is shown (on the review screen the note is above the category chips).
Future<void> scrollTo(WidgetTester t, Finder finder, {Finder? within, double step = 250}) async {
  if (finder.evaluate().isEmpty) {
    final page = within ?? (find.byType(ReviewPage).evaluate().isNotEmpty ? find.byType(ReviewPage) : find.byType(Scaffold).last);
    // The page's own vertical list, not the small scrollables inside text fields.
    final list = find
        .descendant(
            of: page,
            matching: find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical))
        .first;
    for (final dy in [-step, step]) {
      for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
        final before = t.state<ScrollableState>(list).position.pixels;
        await t.drag(list, Offset(0, dy), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 150));
        if (t.state<ScrollableState>(list).position.pixels == before) break; // at the end in this direction
      }
      if (finder.evaluate().isNotEmpty) break;
    }
    if (finder.evaluate().isEmpty) {
      throw TestFailure('Scrolled the whole page both ways without finding ${finder.describeMatch(Plurality.one)}');
    }
  }
  await t.ensureVisible(finder.first);
  await settle(t, const Duration(milliseconds: 300));
}

/// A tab of the floating navigation: Ledger, Scan or Profile.
Finder navTab(String label) => find.descendant(of: find.byType(FloatingNav), matching: find.text(label));

Future<void> openTab(WidgetTester t, String label) => tapOn(t, navTab(label));

/// A navigator context inside the running app, to open a page the way the app does (openPage). HomeShell is
/// offstage while another page covers it, and finders skip offstage widgets by default, so this one doesn't.
BuildContext appContext(WidgetTester t) => t.element(find.byType(HomeShell, skipOffstage: false));

/// The TextField whose decoration has [label] as its label or hint (InputDecoration.labelText / hintText), or,
/// for a field whose label is a separate widget, the TextField around the text [label].
Finder fieldLabelled(String label) {
  final byDecoration = find.byWidgetPredicate(
      (w) => w is TextField && (w.decoration?.labelText == label || w.decoration?.hintText == label));
  final aroundText = find.ancestor(of: find.text(label), matching: find.byType(TextField));
  return find.byElementPredicate(
      (e) => byDecoration.evaluate().contains(e) || aroundText.evaluate().contains(e),
      description: 'text field labelled "$label"');
}

/// Types into the field labelled [label], scrolling to it when it is out of view (finders skip widgets outside
/// the viewport, so a field above or below the visible part of the list is not found until it is scrolled in).
Future<void> typeInto(WidgetTester t, String label, String text, {Finder? within}) async {
  final field = fieldLabelled(label);
  try {
    await waitFor(t, field, timeout: const Duration(seconds: 3));
  } on TestFailure {
    await scrollTo(t, field, within: within);
  }
  await t.ensureVisible(field.first);
  await t.enterText(field.first, text);
  await t.pump(const Duration(milliseconds: 200));
  final typed = t.widget<TextField>(field.first).controller?.text;
  if (typed != null && typed != text) throw TestFailure('Typed "$text" into "$label" but it holds "$typed"');
}

/// Case-insensitive "contains" finder (store names are shown in title case).
Finder textLike(String s) => find.textContaining(RegExp(RegExp.escape(s), caseSensitive: false), findRichText: true);
