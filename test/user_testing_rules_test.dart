// Checks that what the app sends to userTesting passes firestore.rules: keys, values, types and the expression budget.
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/config/feature_flags.dart';
import 'package:keihi/models/user_testing.dart';
import 'package:keihi/screens/testing/expert_review_page.dart';
import 'package:keihi/screens/testing/quick_feedback_page.dart';
import 'package:keihi/screens/testing/usability_test_page.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/user_testing.dart';
import 'support/rules_eval.dart';

/// Firestore evaluates at most 1000 expressions per request and refuses the write past that. It counts more than
/// this test's evaluator: on the Firestore emulator these documents measured 1.4 to 1.6 times the evaluator's count,
/// so a response passes here only if 1.6 times its count stays within 1000.
const _budget = 1000 ~/ 1.6;

/// The documents the app really sends: [UserTesting.submit] with a fake sender. createdAt is what Repo adds (the
/// server time), so it is request.time in the rules.
Future<List<Map<String, dynamic>>> _sent(Future<void> Function(UserTesting ut) send) async {
  final sent = <Map<String, dynamic>>[];
  final ut = UserTesting(
      store: DeviceStore.memory(), deviceModel: () async => 'Xiaomi 23078PND5G', send: (d) async => sent.add({...d, 'createdAt': requestTime}));
  await ut.startTest(); // the made-up tester code, as on a tester's phone
  await ut.setAbout((role: 'student', ageGroup: 'under25', watched: 'alone'));
  await send(ut);
  return sent;
}

/// A short test as a tester does it: five tasks with every outcome, the answers on the statements, and the open
/// questions. [long] fills every text to the app's limit.
Map<String, dynamic> _shortTest({bool pssuq = false, bool long = false}) => usabilityAnswers(
      tasks: [
        TaskResult(1, TaskOutcome.done, stuck: 0, ease: 5, timeMs: 41234, comment: long ? 'x' * 200 : ''),
        TaskResult(2, TaskOutcome.done, stuck: 1, ease: 4, timeMs: 65003, comment: long ? 'x' * 200 : 'took a while'),
        TaskResult(3, TaskOutcome.withHelp, stuck: 2, ease: 3, timeMs: 120500, comment: long ? 'x' * 200 : ''),
        TaskResult(4, TaskOutcome.failed, stuck: 2, ease: 1, timeMs: 90000, comment: long ? 'x' * 200 : ''),
        TaskResult(5, TaskOutcome.skipped, comment: long ? 'x' * 200 : ''),
      ],
      psm1: [4, 5, 4, 3, 5, 4, 4, 5],
      sus: [4, 2, 5, 1, 4, 2, 5, 1, 4, 2],
      pssuq: pssuq ? [1, 2, 3, 0, 4, 5, 6, 7, 1, 2, 3, 4, 5, 6, 7, 0] : null,
      open: long ? ['x' * 400, 'x' * 400, 'x' * 400] : const ['Quick to scan', '', 'Bigger buttons'],
    );

void main() {
  final rules = Rules.parse(File('firestore.rules').readAsStringSync());

  /// Whether the rules let this document be created, and within the budget.
  void expectAllowed(Map<String, dynamic> d, String what) {
    expect(rules.call('validTesting', [d]), isTrue, reason: '$what is refused by the rules');
    expect(rules.count, lessThanOrEqualTo(_budget),
        reason: '$what needs ${rules.count} expressions (Firestore: about ${(rules.count * 1.6).round()} of 1000)');
  }

  bool allowed(Map<String, dynamic> d) {
    try {
      return rules.call('validTesting', [d]);
    } on RulesError {
      return false; // an error in the rules is a refusal in Firestore
    }
  }

  group('what the app sends passes firestore.rules', () {
    test('a full short test (5 tasks, every statement, the open questions) is allowed within the budget', () async {
      for (final (pssuq, long) in [(kIncludePssuq, false), (false, true), (true, true)]) {
        final d = (await _sent((ut) => ut.submit('usability', _shortTest(pssuq: pssuq, long: long)))).single;
        expectAllowed(d, 'the short test (PSSUQ ${pssuq ? 'on' : 'off'}${long ? ', every text at its limit' : ''})');
      }
    });

    test('the values have the types the rules need', () async {
      final d = (await _sent((ut) => ut.submit('usability', _shortTest()))).single;
      expect(d['participantCode'], matches(RegExp(r'^[A-Z0-9]{1,8}$')));
      expect(d['group'], kTesterGroup);
      expect([d['role'], d['ageGroup'], d['watched']], ['student', 'under25', 'alone']);
      expect(d['psm1'], everyElement(isA<int>()));
      expect(d['sus'], everyElement(isA<int>()));
      final tasks = (d['tasks'] as List).cast<Map<String, dynamic>>();
      expect(tasks.map((t) => t['task']), [1, 2, 3, 4, 5]);
      for (final t in tasks) {
        expect(t.values, isNot(contains(null)));
        for (final k in ['task', 'stuck', 'ease', 'timeMs']) {
          if (t.containsKey(k)) expect(t[k], isA<int>(), reason: 'task $k must be an int, not ${t[k].runtimeType}');
        }
      }
      expect(tasks.last.keys, unorderedEquals(['task', 'outcome']), reason: 'a skipped task has no answers');
      for (final k in ['liked', 'change', 'susScore', 'satisfactionPct', 'completionStrict', 'meanTaskTimeS']) {
        expect(d, contains(k));
      }
      expect(d, isNot(contains('confusing')), reason: 'an empty answer is left out, not sent as ""');
    });

    test('quick feedback and an expert review with 30 issues are allowed within the budget', () async {
      final sent = await _sent((ut) async {
        await ut.submit('quick', quickAnswers(5, 'scanning', 'x' * 300, source: 'scanPrompt'));
        await ut.submit('quick', quickAnswers(1, 'other', ''));
        await ut.submit(
            'heuristic',
            heuristicAnswers(
                date: DateTime(2026, 12, 25),
                focus: 'x' * 300,
                noIssue: {2, 7},
                issues: [for (var i = 0; i < kMaxIssues; i++) HeuristicIssue(i % 10 + 1, 'Scan', 'x' * 300, i % 5, 'y' * 300)]),
            code: 'E01');
      });
      expectAllowed(sent[0], 'quick feedback from the scan prompt');
      expectAllowed(sent[1], 'quick feedback without a comment');
      expectAllowed(sent[2], 'an expert review with $kMaxIssues issues');
    });

    test('the rules still refuse wrong values', () async {
      final good = (await _sent((ut) => ut.submit('usability', _shortTest()))).single;
      Map<String, dynamic> change(void Function(Map<String, dynamic> d) f) {
        final d = {
          ...good,
          'tasks': <Object?>[for (final t in good['tasks'] as List) Map<String, dynamic>.of(t as Map<String, dynamic>)],
        };
        f(d);
        return d;
      }

      expect(allowed(good), isTrue);
      final refused = <String, Map<String, dynamic>>{
        'an unanswered statement (null)': change((d) => d['psm1'] = [4, 5, 4, 3, 5, 4, 4, null]),
        'a statement answer of 0': change((d) => d['sus'] = [0, 2, 5, 1, 4, 2, 5, 1, 4, 2]),
        'a statement as a double': change((d) => d['psm1'] = [4.5, 5, 4, 3, 5, 4, 4, 5]),
        '9 SUS answers': change((d) => d['sus'] = [4, 2, 5, 1, 4, 2, 5, 1, 4]),
        'PSSUQ with 15 answers': change((d) => d['pssuq'] = List.filled(15, 1)),
        'a sixth task': change((d) => (d['tasks'] as List).add((d['tasks'] as List).first)),
        'task number 6': change((d) => (d['tasks'] as List)[2]['task'] = 6),
        'a task number as a string': change((d) => (d['tasks'] as List)[0]['task'] = '1'),
        'an unknown outcome': change((d) => (d['tasks'] as List)[4]['outcome'] = 'gaveUp'),
        'an extra key in a task': change((d) => (d['tasks'] as List)[1]['email'] = 'a@b.c'),
        'a task that is not a map': change((d) => (d['tasks'] as List)[0] = 'done'),
        'an extra top-level key': change((d) => d['uid'] = 'abc'),
        'an open answer over 300 characters': change((d) => d['liked'] = 'x' * 301),
        'an unknown role': change((d) => d['role'] = 'teacher'),
        'a lower-case tester code': change((d) => d['participantCode'] = 'tab23cde'),
        'a client time instead of the server time': change((d) => d['createdAt'] = DateTime(2026)),
      };
      for (final e in refused.entries) {
        expect(allowed(e.value), isFalse, reason: '${e.key} should be refused');
      }
    });
  });

  test('values the rules cannot afford to check are dropped when a response is read', () {
    final t = TaskResult.fromMap({'task': 2, 'outcome': 'done', 'stuck': 3, 'ease': 0, 'timeMs': -5, 'comment': 7})!;
    expect([t.stuck, t.ease, t.timeMs, t.comment], [null, null, null, '']);
    final ok = TaskResult.fromMap({'task': 2, 'outcome': 'done', 'stuck': 2, 'ease': 5, 'timeMs': 1500, 'comment': 'x' * 250})!;
    expect([ok.stuck, ok.ease, ok.timeMs, ok.comment.length], [2, 5, 1500, 200]);
    expect(TaskResult.fromMap({'task': 6, 'outcome': 'done'}), isNull);
    expect(HeuristicIssue.fromMap({'heuristic': 3, 'screen': 'Scan', 'text': 'x', 'severity': 5, 'recommendation': ''}), isNull);
    expect(HeuristicIssue.fromMap({'heuristic': 11, 'screen': 'Scan', 'text': 'x', 'severity': 2, 'recommendation': ''}), isNull);
    expect(HeuristicIssue.fromMap({'heuristic': 3, 'screen': 'Scan', 'text': '', 'severity': 2, 'recommendation': ''}), isNull);
    final i = HeuristicIssue.fromMap({'heuristic': 3, 'screen': 1, 'text': 'x' * 400, 'severity': 2, 'recommendation': 'r'})!;
    expect([i.screen, i.text.length, i.recommendation], ['', 300, 'r']);
  });

  test('every key of each response type is listed in the rules', () async {
    final doc = File('docs/user-testing-rules.md').readAsStringSync();
    final sent = await _sent((ut) async {
      await ut.submit('quick', quickAnswers(5, 'scanning', 'ok', source: 'scanPrompt'));
      await ut.submit('usability', _shortTest(pssuq: true));
      await ut.submit(
          'heuristic',
          heuristicAnswers(
              date: DateTime(2026, 12, 23), focus: 'Scan', noIssue: {2}, issues: const [HeuristicIssue(1, 'Scan', 'x', 2, 'y')]));
    });
    final keys = {for (final d in sent) ...d.keys};
    for (final t in (sent[1]['tasks'] as List).cast<Map>()) {
      keys.addAll(t.keys.cast<String>());
    }
    // An issue's keys are not listed: the rules can only afford the issues list's length, and HeuristicIssue.fromMap
    // reads just the five keys it knows.
    expect((sent[2]['issues'] as List).single, isA<Map>());
    for (final k in keys) {
      expect(doc.contains("'$k'"), isTrue, reason: '$k is not in the rules');
    }
    expect(doc, contains("request.auth.uid == '$kResearcherUid'"), reason: 'only the researcher reads responses');
    expect(doc, isNot(contains('YOUR_UID_HERE')));
    expect(doc, contains('allow update, delete: if false;'));
    expect(doc, contains('d.issues.size() <= $kMaxIssues'));
  });

  test('firestore.rules is the complete rules block from docs/user-testing-rules.md, with every existing rule', () {
    final doc = File('docs/user-testing-rules.md').readAsStringSync().replaceAll('\r\n', '\n');
    final block = RegExp(r'## The complete rules \(existing rules \+ user testing\)\n```\n(.*?)```', dotAll: true)
        .firstMatch(doc)!
        .group(1)!;
    final file = File('firestore.rules').readAsStringSync().replaceAll('\r\n', '\n');
    expect(file, block, reason: 'paste the block from the doc into firestore.rules (or the other way round)');
    expect(file, contains('match /users/{uid}/{document=**}'));
    expect(file, contains('allow read, write: if request.auth != null && request.auth.uid == uid;'));
    expect(file, contains('match /reliefs/{year}'));
    expect(file, contains('match /userTesting/{id}'));
    expect(file, contains("request.auth.uid == '$kResearcherUid'"));
  });
}
