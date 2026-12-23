// Tests for user testing on the phone: consent, code and About you, what a response holds (no uid or email), the
// daily limit, offline, the task timer, the scan prompt rules, and the tester screens (one question each, no numbers).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/user_testing.dart';
import 'package:keihi/models/user_testing_text.dart';
import 'package:keihi/screens/testing/help_improve_group.dart';
import 'package:keihi/screens/testing/testing_widgets.dart';
import 'package:keihi/screens/testing/usability_test_page.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/user_testing.dart';
import 'package:keihi/theme/keihi_theme.dart';

var _now = DateTime(2026, 12, 23, 9);

UserTesting _ut(DeviceStore store, List<Map<String, dynamic>> sent, {bool enabled = true}) => UserTesting(
    store: store,
    now: () => _now,
    deviceModel: () async => 'Test Phone',
    enabled: enabled,
    send: (d) async => sent.add(d));

Widget _app(Widget home, {double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      // Reduced animations: answers move on at once, so the tests need no timers.
      builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: true, textScaler: TextScaler.linear(scale)), child: child!),
      home: home,
    );

void main() {
  late DeviceStore store;
  late List<Map<String, dynamic>> sent;
  setUp(() {
    _now = DateTime(2026, 12, 23, 9);
    store = DeviceStore.memory();
    sent = [];
    UserTesting.instance = _ut(store, sent);
  });

  group('service', () {
    test('consent is kept with its date; the code in capitals; About you once', () async {
      final ut = UserTesting.instance;
      expect(await ut.consentDate(), isNull);
      await ut.giveConsent();
      expect(await ut.consentDate(), _now);
      await ut.setCode('p07');
      expect(await ut.code(), 'P07');
      expect(await ut.aboutAsked(), isFalse);
      await ut.setAbout((role: 'student', ageGroup: null, watched: 'alone'));
      expect(await ut.aboutAsked(), isTrue);
      expect((await ut.about()).role, 'student');
    });

    test('a response has the code, group, About you, version and phone; never a uid, name or email', () async {
      final ut = UserTesting.instance;
      await ut.setCode('P01');
      await ut.setAbout((role: 'working', ageGroup: '25plus', watched: null));
      expect(await ut.submit('quick', {'rating': 4, 'category': 'ledger'}), SendOutcome.sent);
      final d = sent.single;
      expect(d['type'], 'quick');
      expect(d['participantCode'], 'P01');
      expect(d['group'], anyOf('alpha', 'beta'));
      expect(d['role'], 'working');
      expect(d['ageGroup'], '25plus');
      expect(d.containsKey('watched'), isFalse);
      expect(d['deviceModel'], 'Test Phone');
      expect(d['appVersion'], isNotEmpty);
      for (final k in ['uid', 'email', 'name', 'store', 'amount']) {
        expect(d.containsKey(k), isFalse, reason: k);
      }
    });

    test('at most 20 a day from one phone; the next day counts again', () async {
      final ut = UserTesting.instance;
      for (var i = 0; i < 20; i++) {
        expect(await ut.submit('quick', {'rating': 3}), SendOutcome.sent);
      }
      expect(await ut.submit('quick', {'rating': 3}), SendOutcome.limit);
      expect(sent, hasLength(20));
      _now = _now.add(const Duration(days: 1));
      expect(await ut.submit('quick', {'rating': 3}), SendOutcome.sent);
    });

    test('offline: the send is queued (Firestore keeps it); an error is reported gently', () async {
      final never = UserTesting(
          store: store, send: (_) => Completer<void>().future, queuedAfter: const Duration(milliseconds: 10));
      expect(await never.submit('quick', {'rating': 3}), SendOutcome.queued);
      final failing = UserTesting(store: store, send: (_) async => throw StateError('denied'));
      expect(await failing.submit('quick', {'rating': 3}), SendOutcome.failed);
    });

    test('switched off: nothing is sent and no prompt shows', () async {
      final off = _ut(store, sent, enabled: false);
      expect(await off.submit('quick', {'rating': 3}), SendOutcome.disabled);
      expect(sent, isEmpty);
      await off.giveConsent();
      await off.setCode('P01');
      for (var i = 0; i < 5; i++) {
        expect(await off.noteScanSaved(), isFalse);
      }
    });

    test('a task start survives leaving the screen (a new instance on the same phone store)', () async {
      await UserTesting.instance.startTask(2);
      _now = _now.add(const Duration(seconds: 42));
      final later = _ut(store, sent);
      expect(await later.isRunning(2), isTrue);
      expect(await later.elapsed(2), 42000);
      await later.saveTaskResult(const TaskResult(2, TaskOutcome.done, timeMs: 42000));
      expect(await later.isRunning(2), isFalse);
      expect((await later.taskResults())[2]!.timeMs, 42000);
    });

    test('scan prompt: from the 3rd scan, only for a tester who agreed, once in 14 days, never after sending', () async {
      final ut = UserTesting.instance;
      expect([await ut.noteScanSaved(), await ut.noteScanSaved(), await ut.noteScanSaved()], [false, false, false],
          reason: 'no consent yet');
      await ut.giveConsent();
      await ut.setCode('P01');
      expect(await ut.noteScanSaved(), isTrue);
      expect(await ut.noteScanSaved(), isFalse, reason: 'shown today');
      _now = _now.add(const Duration(days: 15));
      expect(await ut.noteScanSaved(), isTrue);
      _now = _now.add(const Duration(days: 15));
      await ut.submit('quick', {'rating': 5});
      expect(await ut.noteScanSaved(), isFalse, reason: 'already sent something');
    });

    test('a fresh tester only reaches the prompt on the 3rd scan', () async {
      final ut = UserTesting.instance;
      await ut.giveConsent();
      await ut.setCode('P01');
      expect([await ut.noteScanSaved(), await ut.noteScanSaved(), await ut.noteScanSaved()], [false, false, true]);
    });
  });

  group('screens', () {
    testWidgets('Help improve Keihi: Quick feedback first (highlighted), then the short test; hidden when off', (t) async {
      await t.pumpWidget(_app(const Scaffold(body: SingleChildScrollView(child: HelpImproveGroup()))));
      final quick = t.getTopLeft(find.text(UtText.quickTitle)).dy;
      expect(quick, lessThan(t.getTopLeft(find.text(UtText.testTitle)).dy));
      expect(t.getTopLeft(find.text(UtText.testTitle)).dy, lessThan(t.getTopLeft(find.text(UtText.expertTitle)).dy));
      expect(find.text(UtText.expertSubtitle), findsOneWidget);
      await t.pumpWidget(_app(const Scaffold(body: HelpImproveGroup(enabled: false))));
      expect(find.text(UtText.section.toUpperCase()), findsNothing);
      expect(find.text(UtText.quickTitle), findsNothing);
    });

    testWidgets('first time: consent, code, About you (Skip), then quick feedback sends and says thank you', (t) async {
      await t.pumpWidget(_app(const Scaffold(body: SingleChildScrollView(child: HelpImproveGroup()))));
      await t.tap(find.text(UtText.quickTitle));
      await t.pumpAndSettle();
      expect(find.text(UtText.consentTitle), findsWidgets);
      expect(find.text(UtText.consentGroups.first.$1.toUpperCase()), findsOneWidget);
      expect(find.text(UtText.consentGroups.first.$2), findsOneWidget);
      await t.tap(find.text(UtText.consentAgree));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'p-1');
      await t.tap(find.text(UtText.codeContinue));
      await t.pump();
      expect(find.text(UtText.codeError), findsOneWidget);
      await t.enterText(find.byType(TextField), 'p01');
      await t.tap(find.text(UtText.codeContinue));
      await t.pumpAndSettle();
      expect(find.text(UtText.aboutTitle), findsOneWidget);
      await t.tap(find.widgetWithText(OutlinedButton, UtText.skip));
      await t.pumpAndSettle();
      expect(find.text(UtText.quickQuestion), findsOneWidget);
      final send = find.widgetWithText(FilledButton, UtText.send);
      await t.ensureVisible(send);
      expect(t.widget<FilledButton>(send).onPressed, isNull, reason: 'a face first');
      await t.tap(find.bySemanticsLabel('Good'));
      await t.tap(find.text('Scanning'));
      await t.pump();
      await t.ensureVisible(send);
      await t.tap(send);
      await t.pumpAndSettle();
      expect(find.text(UtText.thanksTitle), findsOneWidget);
      expect(find.text(UtText.thanksSent), findsOneWidget);
      expect(sent.single['rating'], 4);
      expect(sent.single['category'], 'scanning');
      expect(sent.single['participantCode'], 'P01');
      expect(await UserTesting.instance.consentDate(), isNotNull);
    });

    testWidgets('the questionnaire: one statement per screen, word buttons only, Back, then it sends the scores', (t) async {
      final tasks = {
        for (var n = 1; n <= 5; n++)
          n: TaskResult(n, n == 1 ? TaskOutcome.skipped : TaskOutcome.done, stuck: 0, ease: 4, timeMs: 1000 * n),
      };
      await t.pumpWidget(_app(QuestionnairePage(tasks: tasks, includePssuq: false)));
      final total = UtText.psm1.length + UtText.sus.length + 3;
      expect(find.text(UtText.stepOf(1, total)), findsOneWidget);
      expect(find.text(UtText.psm1.first), findsOneWidget);
      // Answers are words; no 1-to-5 numbers anywhere on the button list.
      for (final e in find.byType(BigChoice).evaluate()) {
        expect(RegExp(r'\d').hasMatch((e.widget as BigChoice).label), isFalse);
      }
      expect(find.byType(BigChoice), findsNWidgets(5));
      await t.tap(find.text('Agree'));
      await t.pumpAndSettle();
      expect(find.text(UtText.stepOf(2, total)), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text(UtText.psm1.first), findsOneWidget, reason: 'Back goes one step');
      for (var i = 0; i < UtText.psm1.length + UtText.sus.length; i++) {
        await t.tap(find.text('Not sure'));
        await t.pumpAndSettle();
      }
      expect(find.text(UtText.open.first), findsOneWidget);
      await t.tap(find.widgetWithText(TextButton, UtText.skip));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'The scan button');
      await t.tap(find.text(UtText.next));
      await t.pumpAndSettle();
      await t.tap(find.text(UtText.finish));
      await t.pumpAndSettle();
      expect(find.text(UtText.thanksTitle), findsOneWidget);
      final d = sent.single;
      expect(d['type'], 'usability');
      expect(d['susScore'], 50);
      expect(d['satisfactionPct'], 60);
      expect(d['completionStrict'], 100);
      expect(d['confusing'], 'The scan button');
      expect(d.containsKey('liked'), isFalse);
      expect(d.containsKey('pssuq'), isFalse);
      expect((d['tasks'] as List), hasLength(5));
    });

    testWidgets('PSSUQ part (when on): seven points with words at the ends, Not applicable, and Skip this part', (t) async {
      final tasks = {for (var n = 1; n <= 5; n++) n: TaskResult(n, TaskOutcome.done, stuck: 0, ease: 5, timeMs: 1000)};
      await t.pumpWidget(_app(QuestionnairePage(tasks: tasks, includePssuq: true)));
      for (var i = 0; i < UtText.psm1.length + UtText.sus.length; i++) {
        await t.tap(find.text('Agree'));
        await t.pumpAndSettle();
      }
      expect(find.text(UtText.pssuq.first), findsOneWidget);
      expect(find.text(UtText.pssuqAgree), findsOneWidget);
      expect(find.text(UtText.pssuqDisagree), findsOneWidget);
      expect(find.bySemanticsLabel(UtText.pssuqPoints[3]), findsOneWidget);
      await t.ensureVisible(find.text(UtText.notApplicable));
      await t.tap(find.text(UtText.notApplicable));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel(UtText.pssuqPoints[1]));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, UtText.skipPart));
      await t.pumpAndSettle();
      expect(find.text(UtText.open.first), findsOneWidget, reason: 'the rest of the part is skipped');
      for (var i = 0; i < 3; i++) {
        await t.tap(find.widgetWithText(TextButton, UtText.skip));
        await t.pumpAndSettle();
      }
      final d = sent.single;
      expect((d['pssuq'] as List).take(3), [0, 2, 0]);
      expect(d['sysUse'], 2);
    });

    testWidgets('tasks: Start shows the dot (no clock), I\'m done asks three quick taps and a comment', (t) async {
      await UserTesting.instance.setCode('P01');
      await t.pumpWidget(_app(const UsabilityTestPage()));
      await t.pumpAndSettle();
      expect(find.text('${UtText.testingAs} P01'), findsOneWidget);
      expect(find.text(UtText.skipRegistered), findsOneWidget);
      final next = find.widgetWithText(FilledButton, UtText.nextQuestions);
      expect(t.widget<FilledButton>(next).onPressed, isNull);
      await t.tap(find.text(UtText.skipRegistered));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(UtText.start).first);
      await t.pumpAndSettle();
      await t.tap(find.text(UtText.start).first);
      await t.pumpAndSettle();
      expect(find.byType(PulsingDot), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d+:\d\d|\d+ ?s\b')), findsNothing, reason: 'no clock');
      _now = _now.add(const Duration(seconds: 30));
      await t.ensureVisible(find.text(UtText.imDone));
      await t.pumpAndSettle();
      await t.tap(find.text(UtText.imDone));
      await t.pumpAndSettle();
      expect(find.text(UtText.outcomeQuestion), findsOneWidget);
      await t.tap(find.text(UtText.outcomes[1]));
      await t.pumpAndSettle();
      await t.tap(find.text(UtText.stuck[1]));
      await t.pumpAndSettle();
      expect(find.byIcon(kFaces[0]), findsOneWidget);
      await t.ensureVisible(find.text(UtText.easeFaces[3]));
      await t.tap(find.text(UtText.easeFaces[3]));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, UtText.skip));
      await t.pumpAndSettle();
      expect(find.text(UtText.outcomes[1]), findsOneWidget, reason: 'the card says how it went');
      final r = (await UserTesting.instance.taskResults())[2]!;
      expect((r.outcome, r.stuck, r.ease, r.timeMs), (TaskOutcome.withHelp, 1, 4, 30000));
    });

    testWidgets('largest text on a small phone: the tester screens do not overflow', (t) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await UserTesting.instance.setCode('P01');
      await t.pumpWidget(_app(const UsabilityTestPage(), scale: 2));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(_app(const TaskQuestionsPage(task: 2, timeMs: 1000), scale: 2));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(_app(const QuestionnairePage(tasks: {}, includePssuq: true), scale: 2));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });
}
