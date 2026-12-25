// Tests for the user-testing maths: SUS, PSSUQ subscales with N.A., satisfaction percent, completion rates, task
// times, stuck level, heuristic severity, the Chapter 4 tables, the CSV and the tester code check.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/user_testing.dart';

void main() {
  group('SUS', () {
    test('all 3s give 50', () => expect(susScore(List.filled(10, 3)), 50));
    test('best answers (5 on odd, 1 on even) give 100', () => expect(susScore([5, 1, 5, 1, 5, 1, 5, 1, 5, 1]), 100));
    test('worst answers (1 on odd, 5 on even) give 0', () => expect(susScore([1, 5, 1, 5, 1, 5, 1, 5, 1, 5]), 0));
    test('a mixed set follows the course formula', () {
      // odd 4+4+3+5+4 = 20 -> 15; even 2+1+2+2+1 = 8 -> 17; (15 + 17) x 2.5 = 80
      expect(susScore([4, 2, 4, 1, 3, 2, 5, 2, 4, 1]), 80);
    });
    test('missing or out-of-range answers give no score', () {
      expect(susScore(List.filled(9, 3)), isNull);
      expect(susScore([3, 3, 3, 3, 3, 3, 3, 3, 3, null]), isNull);
      expect(susScore([3, 3, 3, 3, 3, 3, 3, 3, 3, 6]), isNull);
    });
  });

  group('PSSUQ', () {
    test('subscale means over items 1-6, 7-12, 13-16 and 1-16', () {
      final a = [for (var i = 1; i <= 16; i++) i <= 6 ? 1 : (i <= 12 ? 3 : 5)];
      final p = PssuqScores.of(a);
      expect(p.sysUse, 1);
      expect(p.infoQual, 3);
      expect(p.interQual, 5);
      expect(p.overall, closeTo((6 * 1 + 6 * 3 + 4 * 5) / 16, 1e-9));
    });
    test('N.A. (0 or null) is left out of the means', () {
      final a = List<int?>.filled(16, 2);
      a[0] = 0; // N.A.
      a[1] = null; // not answered
      a[6] = 7;
      for (var i = 12; i < 16; i++) {
        a[i] = 0; // the whole interface part N.A.
      }
      final p = PssuqScores.of(a);
      expect(p.sysUse, 2); // items 3-6 only
      expect(p.infoQual, closeTo((7 + 2 * 5) / 6, 1e-9));
      expect(p.interQual, isNull);
      expect(p.overall, closeTo((2 * 4 + 7 + 2 * 5) / 10, 1e-9));
    });
  });

  test('satisfaction percent = total / maximum x 100, and the mean', () {
    expect(satisfactionPercent([5, 5, 5, 5, 5, 5, 5, 5]), 100);
    expect(satisfactionPercent([4, 4, 4, 4, 3, 3, 3, 3]), closeTo(28 / 40 * 100, 1e-9));
    expect(satisfactionMean([4, 4, 4, 4, 3, 3, 3, 3]), 3.5);
    expect(satisfactionPercent([]), isNull);
  });

  group('tasks', () {
    final rs = [
      const TaskResult(1, TaskOutcome.skipped),
      const TaskResult(2, TaskOutcome.done, stuck: 0, ease: 5, timeMs: 30000),
      const TaskResult(3, TaskOutcome.withHelp, stuck: 1, ease: 3, timeMs: 60000),
      const TaskResult(4, TaskOutcome.failed, stuck: 2, ease: 1, timeMs: 900000),
      const TaskResult(5, TaskOutcome.done, stuck: 0, ease: 4, timeMs: 15000),
    ];
    test('completion: strict counts only "I did it"; lenient adds "with help"; skipped is left out', () {
      final c = completionRates(rs);
      expect(c.attempted, 4);
      expect(c.strict, 50);
      expect(c.lenient, 75);
      expect(completionRates(const [TaskResult(1, TaskOutcome.skipped)]).strict, isNull);
    });
    test('mean time counts successful tasks only (the failed one is left out)', () {
      expect(meanTaskTimeMs(rs), (30000 + 60000 + 15000) / 3);
    });
    test('mean ease, mean stuck level and the share not stuck', () {
      expect(meanEase(rs), (5 + 3 + 1 + 4) / 4);
      expect(meanStuck(rs), (0 + 1 + 2 + 0) / 4);
      expect(notStuckShare(rs), 50);
    });
    test('a task result survives the trip through a map', () {
      final r = TaskResult.fromMap(rs[2].toMap())!;
      expect((r.task, r.outcome, r.stuck, r.ease, r.timeMs), (3, TaskOutcome.withHelp, 1, 3, 60000));
    });
  });

  group('heuristic severity', () {
    const issues = [
      HeuristicIssue(1, 'Scan', 'No progress shown', 3, 'Show a progress bar'),
      HeuristicIssue(1, 'Home', 'Small label', 1, ''),
      HeuristicIssue(5, 'Review', 'Delete without warning', 4, 'Confirm first'),
      HeuristicIssue(1, 'Ledger', 'Total unclear', 3, 'Label it'),
    ];
    test('per heuristic: count, mean and max severity, issues worst first', () {
      final s = summariseHeuristics(issues);
      expect(s, hasLength(10));
      expect(s[0].count, 3);
      expect(s[0].meanSeverity, closeTo(7 / 3, 1e-9));
      expect(s[0].maxSeverity, 3);
      expect(s[0].issues.map((i) => i.text), ['No progress shown', 'Total unclear', 'Small label']);
      expect(s[4].maxSeverity, 4);
      expect(s[1].count, 0);
      expect(s[1].maxSeverity, isNull);
      expect(s[1].meanSeverity, isNull);
    });
    test('all issues sorted by severity, worst first', () {
      expect(issuesBySeverity(issues).map((i) => i.severity), [4, 3, 3, 1]);
    });
    test('table (c) names the main issue and its recommendation', () {
      final t = heuristicTable(summariseHeuristics(issues), List.generate(10, (i) => 'Name ${i + 1}'));
      expect(t, contains('H1 Name 1\t3\t3\tNo progress shown\tShow a progress bar'));
      expect(t, contains('H2 Name 2\t0\t-\t-\t-'));
    });
  });

  group('results across participants', () {
    final responses = [
      UtResponse({
        'type': 'usability',
        'participantCode': 'P01',
        'group': 'beta',
        'role': 'student',
        'sus': [5, 1, 5, 1, 5, 1, 5, 1, 5, 1],
        'psm1': [5, 5, 5, 5, 5, 5, 5, 5],
        'tasks': [
          {'task': 2, 'outcome': 'done', 'stuck': 0, 'ease': 5, 'timeMs': 20000},
        ],
      }),
      UtResponse({
        'type': 'usability',
        'participantCode': 'P02',
        'group': 'alpha',
        'sus': List.filled(10, 3),
        'psm1': List.filled(8, 3),
        'tasks': [
          {'task': 2, 'outcome': 'failed', 'stuck': 2, 'ease': 1, 'timeMs': 99000},
        ],
      }),
      const UtResponse({'type': 'quick', 'participantCode': 'P01', 'rating': 4, 'category': 'scanning'}),
    ];
    test('two people on the same phone (one code, different answers) are two participants', () {
      final shared = [
        const UtResponse({'type': 'usability', 'participantCode': 'TAB23CDE', 'sus': [5, 1, 5, 1, 5, 1, 5, 1, 5, 1]}),
        const UtResponse({'type': 'usability', 'participantCode': 'TAB23CDE', 'sus': [3, 3, 3, 3, 3, 3, 3, 3, 3, 3]}),
        const UtResponse({'type': 'quick', 'participantCode': 'TAB23CDE', 'rating': 5, 'category': 'other'}),
      ];
      final s = UsabilitySummary(shared);
      expect(s.participants, 2, reason: 'each usability response is one person; quick feedback is not counted');
      expect(s.meanSus, 75, reason: 'both answers count: (100 + 50) / 2');
    });

    test('means, filters and tables', () {
      final all = UsabilitySummary(responses);
      expect(all.participants, 2);
      expect(all.meanSus, 75);
      expect(all.satisfaction, 4);
      expect(all.satisfactionPct, 80);
      expect(completionRates(all.task(2)).strict, 50);
      expect(meanTaskTimeMs(all.task(2)), 20000);
      final beta = UsabilitySummary(responses.where(const UtFilter(group: 'beta').matches));
      expect(beta.participants, 1);
      expect(beta.meanSus, 100);
      expect(UsabilitySummary(responses.where(const UtFilter(role: 'working').matches)).participants, 0);
      final m = metricTable(all);
      expect(m, contains('SUS score\t>= 70\t75.0\tPass'));
      expect(m, contains('Satisfaction (mean of 5)\t>= 4.0\t4.00 (80%)\tPass'));
      expect(m, contains('Task completion (without help)\t>= 80%\t50%\tFail'));
      expect(taskTable(all, ['A', 'B', 'C', 'D', 'E']), contains('2. B\t50% / 50%\t20.0 s\t1.00\t3.00'));
    });
  });

  group('CSV', () {
    test('a header, one row per response, one row per heuristic issue, quoted fields', () {
      final csv = buildCsv([
        UtResponse({'type': 'quick', 'participantCode': 'P01', 'rating': 5, 'category': 'ledger', 'comment': 'Nice, "clear"'},
            DateTime.utc(2026, 12, 23, 10)),
        const UtResponse({
          'type': 'usability',
          'participantCode': 'P02',
          'sus': [3, 3, 3, 3, 3, 3, 3, 3, 3, 3],
          'psm1': [4, 4, 4, 4, 4, 4, 4, 4],
          'pssuq': [0, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2],
          'tasks': [
            {'task': 1, 'outcome': 'skipped'},
            {'task': 2, 'outcome': 'done', 'stuck': 0, 'ease': 4, 'timeMs': 12345},
          ],
          'liked': 'Fast\nscan',
        }),
        const UtResponse({
          'type': 'heuristic',
          'participantCode': 'E01',
          'issues': [
            {'heuristic': 3, 'screen': 'Review', 'text': 'No undo', 'severity': 3, 'recommendation': 'Add undo'},
            {'heuristic': 1, 'screen': 'Scan', 'text': 'Slow', 'severity': 2, 'recommendation': ''},
          ],
        }),
        const UtResponse({'type': 'heuristic', 'participantCode': 'E02', 'issues': []}),
      ]);
      final lines = csv.trimRight().split('\r\n');
      final header = lines.first.split(',');
      expect(header.take(4), ['type', 'participantCode', 'createdAt', 'group']);
      expect(lines.where((l) => l.startsWith('heuristic,')), hasLength(3)); // two issues + one "none" row
      expect(csv, contains('"Nice, ""clear"""'));
      expect(csv, contains('2026-12-23T10:00:00.000Z'));
      expect(csv, contains('"Fast\nscan"'));
      final usability = lines.firstWhere((l) => l.startsWith('usability,')).split(',');
      expect(usability[header.indexOf('susScore')], '50.0');
      expect(usability[header.indexOf('t2_timeS')], '12.3');
      expect(usability[header.indexOf('t1_outcome')], 'skipped');
      expect(usability[header.indexOf('pssuq_1')], 'NA');
      expect(usability[header.indexOf('satisfactionPct')], '80.0');
      expect(csvField('plain'), 'plain');
    });
  });

  test('tester code: up to 8 letters or digits, stored in capitals', () {
    expect(normaliseParticipantCode('p01'), 'P01');
    expect(normaliseParticipantCode(' P01 '), 'P01');
    expect(normaliseParticipantCode('ABCD1234'), 'ABCD1234');
    expect(normaliseParticipantCode('ABCD12345'), isNull);
    expect(normaliseParticipantCode(''), isNull);
    expect(normaliseParticipantCode('P-01'), isNull);
    expect(normaliseParticipantCode('P 01'), isNull);
    expect(normaliseParticipantCode('Pé1'), isNull);
  });
}
