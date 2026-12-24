// Checks that every field the app sends to userTesting is one the rules in docs/user-testing-rules.md allow.
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/config/feature_flags.dart';
import 'package:keihi/models/user_testing.dart';
import 'package:keihi/screens/testing/expert_review_page.dart';
import 'package:keihi/screens/testing/quick_feedback_page.dart';
import 'package:keihi/screens/testing/usability_test_page.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/user_testing.dart';

void main() {
  test('every key of each response type is listed in the rules', () async {
    final rules = File('docs/user-testing-rules.md').readAsStringSync();
    final sent = <Map<String, dynamic>>[];
    final ut = UserTesting(store: DeviceStore.memory(), deviceModel: () async => 'X', send: (d) async => sent.add(d));
    await ut.setCode('P01');
    await ut.setAbout((role: 'student', ageGroup: 'under25', watched: 'alone'));
    await ut.submit('quick', quickAnswers(5, 'scanning', 'ok', source: 'scanPrompt'));
    await ut.submit(
        'usability',
        usabilityAnswers(
          tasks: const [TaskResult(1, TaskOutcome.done, stuck: 0, ease: 5, timeMs: 1, comment: 'c')],
          psm1: List.filled(8, 4),
          sus: List.filled(10, 3),
          pssuq: List.filled(16, 2),
          open: const ['a', 'b', 'c'],
        ));
    await ut.submit(
        'heuristic',
        heuristicAnswers(
            date: DateTime(2026, 12, 23),
            focus: 'Scan',
            noIssue: {2},
            issues: const [HeuristicIssue(1, 'Scan', 'x', 2, 'y')]));
    final keys = {for (final d in sent) ...d.keys, 'createdAt'};
    for (final t in (sent[1]['tasks'] as List).cast<Map>()) {
      keys.addAll(t.keys.cast<String>());
    }
    for (final i in (sent[2]['issues'] as List).cast<Map>()) {
      keys.addAll(i.keys.cast<String>());
    }
    for (final k in keys) {
      expect(rules.contains("'$k'"), isTrue, reason: '$k is not in the rules');
    }
    expect(rules, contains("request.auth.uid == '$kResearcherUid'"), reason: 'only the researcher reads responses');
    expect(rules, isNot(contains('YOUR_UID_HERE')));
    expect(rules, contains('allow update, delete: if false;'));
    expect(rules, contains('issueOk(d.issues, ${kMaxIssues - 1})'));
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
