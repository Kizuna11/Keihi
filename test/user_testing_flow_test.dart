// Tests for user testing on the phone: consent, code and About you, what a response holds (no uid or email), the
// daily limit, offline, the task timer, the scan prompt rules, and the tester screens (one question each, no numbers).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/user_testing.dart';
import 'package:keihi/models/user_testing_text.dart';
import 'package:keihi/screens/testing/help_improve_group.dart';
import 'package:keihi/screens/testing/quick_feedback_page.dart';
import 'package:keihi/screens/testing/tester_setup.dart';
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

  test('the automatic code: T and 7 letters or digits, kept, and new after Next person', () async {
    final ut = UserTesting.instance;
    final c = await ut.ensureCode();
    expect(c, matches(RegExp(r'^T[A-Z0-9]{7}$')));
    expect(normaliseParticipantCode(c), c, reason: 'the rules accept it');
    expect(await ut.ensureCode(), c);
    await ut.startTest();
    expect(await ut.consentDate(), _now);
    await ut.resetTester();
    expect(await ut.consentDate(), isNull);
    expect(await ut.code(), isNull);
  });

  group('screens', () {
    Widget settings({bool evaluator = false}) =>
        _app(Scaffold(body: SingleChildScrollView(child: HelpImproveGroup(evaluatorMode: evaluator))));

    testWidgets('two tiles for testers: Share feedback first, then the short test; Expert review only for evaluators',
        (t) async {
      await t.pumpWidget(settings());
      expect(find.text(UtText.quickTitle), findsOneWidget);
      expect(find.text('Takes 20 seconds'), findsOneWidget);
      expect(find.text(UtText.testTitle), findsOneWidget);
      expect(find.text('About 5 minutes'), findsOneWidget);
      expect(t.getTopLeft(find.text(UtText.quickTitle)).dy, lessThan(t.getTopLeft(find.text(UtText.testTitle)).dy));
      expect(find.text(UtText.expertTitle), findsNothing);
      expect(find.text(UtText.resultsTitle), findsNothing);
      await t.pumpWidget(settings(evaluator: true));
      expect(find.text(UtText.expertTitle), findsOneWidget);
      await t.pumpWidget(_app(const Scaffold(body: HelpImproveGroup(enabled: false))));
      expect(find.text(UtText.section.toUpperCase()), findsNothing);
      expect(find.text(UtText.quickTitle), findsNothing);
    });

    testWidgets('Share feedback: one screen, a face shows the comment and Send, then a thank-you that closes itself',
        (t) async {
      await t.pumpWidget(settings());
      await t.tap(find.text(UtText.quickTitle));
      await t.pumpAndSettle();
      expect(find.text(UtText.quickQuestion), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'no consent, code or profile; the comment waits for a face');
      expect(find.text(UtText.send), findsNothing);
      await t.tap(find.bySemanticsLabel('Good'));
      await t.pumpAndSettle();
      expect(find.text(UtText.commentHint), findsOneWidget);
      expect(find.text(UtText.anonymousNote), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Nice and quick');
      await t.tap(find.text(UtText.send));
      await t.pumpAndSettle();
      expect(find.text(UtText.thanksTitle), findsOneWidget);
      expect(find.byType(DoneCheck), findsOneWidget);
      final d = sent.single;
      expect((d['rating'], d['category'], d['comment'], d['source']), (4, 'other', 'Nice and quick', 'settings'));
      expect(d['participantCode'] as String, matches(RegExp(r'^T[A-Z0-9]{7}$')));
      expect(await UserTesting.instance.consentDate(), isNull);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text(UtText.thanksTitle), findsNothing, reason: 'closed itself');
      expect(find.text(UtText.quickTitle), findsOneWidget);
    });

    testWidgets('the short test: one intro with Start (the agreement), no code; then the tasks; next time straight in',
        (t) async {
      await t.pumpWidget(settings());
      await t.tap(find.text(UtText.testTitle));
      await t.pumpAndSettle();
      for (final line in UtText.introLines) {
        expect(find.text(line), findsOneWidget);
      }
      expect(find.textContaining(RegExp(r'\bcode\b', caseSensitive: false)), findsNothing);
      expect(find.text(UtText.aboutTitle), findsNothing);
      await t.tap(find.text(UtText.introStart));
      await t.pumpAndSettle();
      expect(find.text(UtText.tasksTitle), findsOneWidget);
      expect(await UserTesting.instance.consentDate(), _now);
      expect(find.textContaining(RegExp(r'\bT[A-Z0-9]{7}\b')), findsNothing, reason: 'the code is never shown');
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.tap(find.text(UtText.testTitle));
      await t.pumpAndSettle();
      expect(find.text(UtText.tasksTitle), findsOneWidget, reason: 'no intro the second time');
    });

    testWidgets('tasks: a big Start, the pulsing dot (no clock), three taps, and Skip on the comment', (t) async {
      await t.pumpWidget(_app(const UsabilityTestPage()));
      await t.pumpAndSettle();
      expect(find.text(UtText.skipRegistered), findsOneWidget);
      final next = find.widgetWithText(FilledButton, UtText.nextQuestions);
      expect(t.widget<FilledButton>(next).onPressed, isNull);
      await t.tap(find.text(UtText.skipRegistered));
      await t.pumpAndSettle();
      final start = find.widgetWithText(FilledButton, UtText.start).first;
      expect(t.getSize(start).height, greaterThanOrEqualTo(56));
      await t.ensureVisible(start);
      await t.pumpAndSettle();
      await t.tap(start);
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
      expect(find.text(UtText.taskComment), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'no typing unless they choose to');
      await t.tap(find.widgetWithText(BigChoice, UtText.skip));
      await t.pumpAndSettle();
      expect(find.text(UtText.outcomes[1]), findsOneWidget, reason: 'the card says how it went');
      final r = (await UserTesting.instance.taskResults())[2]!;
      expect((r.outcome, r.stuck, r.ease, r.timeMs, r.comment), (TaskOutcome.withHelp, 1, 4, 30000, ''));
    });

    final fiveTasks = {
      for (var n = 1; n <= 5; n++)
        n: TaskResult(n, n == 1 ? TaskOutcome.skipped : TaskOutcome.done, stuck: 0, ease: 4, timeMs: 1000 * n),
    };

    testWidgets('questions: PSM1 first, then the usability statements, word buttons only; About you at the end; Done sends',
        (t) async {
      String? popped;
      await t.pumpWidget(_app(Builder(
          builder: (c) => Scaffold(
              body: TextButton(
                  onPressed: () async => popped = await Navigator.push<String>(
                      c, MaterialPageRoute(builder: (_) => QuestionnairePage(tasks: fiveTasks, includePssuq: false))),
                  child: const Text('go'))))));
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      final total = UtText.psm1.length + UtText.sus.length + 3;
      expect(find.text(UtText.stepOf(1, total)), findsOneWidget);
      expect(find.text(UtText.psm1.first), findsOneWidget);
      for (final e in find.byType(BigChoice).evaluate()) {
        expect(RegExp(r'\d').hasMatch((e.widget as BigChoice).label), isFalse);
      }
      expect(find.byType(BigChoice), findsNWidgets(5));
      await t.tap(find.text('Agree'));
      await t.pumpAndSettle();
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text(UtText.psm1.first), findsOneWidget, reason: 'Back goes one step');
      for (var i = 0; i < UtText.psm1.length; i++) {
        await t.tap(find.text('Not sure'));
        await t.pumpAndSettle();
      }
      expect(find.text(UtText.sus.first), findsOneWidget, reason: 'the usability statements come after PSM1');
      for (var i = 0; i < UtText.sus.length; i++) {
        await t.tap(find.text('Not sure'));
        await t.pumpAndSettle();
      }
      expect(find.text(UtText.open.first), findsOneWidget);
      await t.tap(find.widgetWithText(BigChoice, UtText.skip));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(BigChoice, UtText.addComment));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'The scan button');
      await t.tap(find.text(UtText.next));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(BigChoice, UtText.skip));
      await t.pumpAndSettle();
      // The thank-you, with the optional About you card.
      expect(find.text(UtText.thanksTitle), findsOneWidget);
      expect(find.text(UtText.aboutTitle), findsOneWidget);
      await t.scrollUntilVisible(find.text(UtText.nextPerson), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(UtText.nextPerson), findsOneWidget);
      await t.scrollUntilVisible(find.widgetWithText(ChoiceChip, 'Student'), -200, scrollable: find.byType(Scrollable).first);
      expect(sent, isEmpty, reason: 'sent from the thank-you, so it carries About you');
      await t.tap(find.widgetWithText(ChoiceChip, 'Student'));
      await t.pump();
      await t.scrollUntilVisible(find.widgetWithText(FilledButton, UtText.done), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.widgetWithText(FilledButton, UtText.done));
      await t.pumpAndSettle();
      expect(popped, QuestionnairePage.done);
      final d = sent.single;
      expect(d['type'], 'usability');
      expect(d['role'], 'student');
      expect(d['susScore'], 50);
      expect(d['satisfactionPct'], 60);
      expect(d['completionStrict'], 100);
      expect(d['confusing'], 'The scan button');
      expect(d.containsKey('liked'), isFalse);
      expect(d.containsKey('pssuq'), isFalse);
      expect((d['tasks'] as List), hasLength(5));
    });

    testWidgets('the thank-you: Skip hides About you; Next person sends and clears the tester', (t) async {
      await UserTesting.instance.startTest();
      String? popped;
      await t.pumpWidget(_app(Builder(
          builder: (c) => Scaffold(
              body: TextButton(
                  onPressed: () async => popped = await Navigator.push<String>(
                      c, MaterialPageRoute(builder: (_) => QuestionnairePage(tasks: fiveTasks, includePssuq: false))),
                  child: const Text('go'))))));
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      for (var i = 0; i < UtText.psm1.length + UtText.sus.length; i++) {
        await t.tap(find.text('Agree'));
        await t.pumpAndSettle();
      }
      for (var i = 0; i < 3; i++) {
        await t.tap(find.widgetWithText(BigChoice, UtText.skip));
        await t.pumpAndSettle();
      }
      await t.tap(find.widgetWithText(ChoiceChip, 'Working'));
      await t.pump();
      await t.tap(find.widgetWithText(TextButton, UtText.skip));
      await t.pump();
      expect(find.text(UtText.aboutTitle), findsNothing);
      await t.scrollUntilVisible(find.text(UtText.nextPerson), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text(UtText.nextPerson));
      await t.pumpAndSettle();
      expect(popped, QuestionnairePage.nextPerson);
      expect(sent.single.containsKey('role'), isFalse, reason: 'Skip drops the chips');
      expect(await UserTesting.instance.consentDate(), isNull, reason: 'the next person sees the intro');
      expect(await UserTesting.instance.code(), isNull);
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
        await t.tap(find.widgetWithText(BigChoice, UtText.skip));
        await t.pumpAndSettle();
      }
      await t.scrollUntilVisible(find.widgetWithText(FilledButton, UtText.done), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.widgetWithText(FilledButton, UtText.done));
      await t.pumpAndSettle();
      final d = sent.single;
      expect((d['pssuq'] as List).take(3), [0, 2, 0]);
      expect(d['sysUse'], 2);
    });

    testWidgets('largest text on a small phone: the tester screens do not overflow', (t) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      for (final page in [
        const QuickFeedbackPage(),
        const TestIntroPage(),
        const UsabilityTestPage(),
        const TaskQuestionsPage(task: 2, timeMs: 1000),
        const QuestionnairePage(tasks: {}, includePssuq: true),
      ]) {
        await t.pumpWidget(_app(page, scale: 2));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '${page.runtimeType}');
      }
      await t.pumpWidget(_app(const QuickFeedbackPage(), scale: 2));
      await t.tap(find.bySemanticsLabel('Very good'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });
}
