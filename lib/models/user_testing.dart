// User-testing data and scoring (ISO/IEC 9126-4 metrics, SUS, PSSUQ, PSM1 satisfaction, heuristic severity) and the CSV.

/// Tester codes: 1 to 8 letters or digits (for example P01). Stored in capitals.
String? normaliseParticipantCode(String raw) {
  final c = raw.trim().toUpperCase();
  return RegExp(r'^[A-Z0-9]{1,8}$').hasMatch(c) ? c : null;
}

/// How a task went, as the tester (or the observer) said. [skipped] (task 1 when already registered) is left out of
/// every rate.
enum TaskOutcome { done, withHelp, failed, skipped }

/// One task's result. [stuck]: 0 no, 1 a little, 2 yes. [ease]: the single ease question, 1 very hard to 5 very easy.
/// [timeMs]: from Start to "I'm done", measured silently.
class TaskResult {
  final int task; // 1 to 5
  final TaskOutcome outcome;
  final int? stuck;
  final int? ease;
  final int? timeMs;
  final String comment;
  const TaskResult(this.task, this.outcome, {this.stuck, this.ease, this.timeMs, this.comment = ''});

  bool get attempted => outcome != TaskOutcome.skipped;
  bool get completed => outcome == TaskOutcome.done || outcome == TaskOutcome.withHelp;

  Map<String, dynamic> toMap() => {
        'task': task,
        'outcome': outcome.name,
        'stuck': ?stuck,
        'ease': ?ease,
        'timeMs': ?timeMs,
        if (comment.isNotEmpty) 'comment': comment,
      };

  /// A stored task, read back. The Firestore rules can only afford to check its keys, number and outcome, so a value
  /// out of range is dropped here (stuck 0 to 2, ease 1 to 5, a time of 0 to 24 hours) and the comment is text of at
  /// most 200 characters.
  static TaskResult? fromMap(Object? m) {
    if (m is! Map) return null;
    final task = m['task'];
    final outcome = TaskOutcome.values.where((o) => o.name == m['outcome']).firstOrNull;
    if (task is! int || task < 1 || task > 5 || outcome == null) return null;
    int? i(Object? v, int lo, int hi) => v is num && v >= lo && v <= hi ? v.toInt() : null;
    final c = m['comment'];
    return TaskResult(task, outcome,
        stuck: i(m['stuck'], 0, 2),
        ease: i(m['ease'], 1, 5),
        timeMs: i(m['timeMs'], 0, 86400000),
        comment: c is String ? (c.length > 200 ? c.substring(0, 200) : c) : '');
  }
}

double? _mean(Iterable<num> xs) => xs.isEmpty ? null : xs.fold<double>(0, (a, b) => a + b) / xs.length;

/// SUS (course sample): (sum of odd items - 5) + (25 - sum of even items), times 2.5. 0 to 100; null unless all 10
/// answers are 1 to 5.
double? susScore(List<int?> a) {
  if (a.length != 10 || a.any((x) => x == null || x < 1 || x > 5)) return null;
  var odd = 0, even = 0;
  for (var i = 0; i < 10; i++) {
    if (i.isEven) {
      odd += a[i]!; // items 1, 3, 5, 7, 9
    } else {
      even += a[i]!;
    }
  }
  return ((odd - 5) + (25 - even)) * 2.5;
}

/// SUS 70 or more: adequate usability (course material).
const kSusPass = 70.0;

/// PSSUQ means (1 = best, 7 = worst) of the answered items; 0 or null is "not applicable" and left out.
class PssuqScores {
  final double? overall, sysUse, infoQual, interQual;
  const PssuqScores(this.overall, this.sysUse, this.infoQual, this.interQual);

  factory PssuqScores.of(List<int?> a) {
    double? range(int from, int to) => _mean([
          for (var i = from; i <= to && i <= a.length; i++)
            if (a[i - 1] case final v? when v >= 1 && v <= 7) v,
        ]);
    return PssuqScores(range(1, 16), range(1, 6), range(7, 12), range(13, 16));
  }
}

/// PSM1: total score / maximum possible score x 100, for 1 to 5 answers.
double? satisfactionPercent(List<int?> a) {
  final xs = a.whereType<int>().where((x) => x >= 1 && x <= 5).toList();
  if (xs.isEmpty) return null;
  return xs.fold(0, (s, x) => s + x) / (xs.length * 5) * 100;
}

double? satisfactionMean(List<int?> a) => _mean(a.whereType<int>().where((x) => x >= 1 && x <= 5));

/// Satisfaction target: a mean of 4.0 out of 5.
const kSatisfactionTarget = 4.0;

/// Task completion target: 80% of attempted tasks completed.
const kCompletionTarget = 80.0;

/// Completion rates in percent over attempted (not skipped) tasks: [strict] counts only tasks done without help,
/// [lenient] also counts tasks done with help.
({double? strict, double? lenient, int attempted}) completionRates(Iterable<TaskResult> rs) {
  final tried = rs.where((r) => r.attempted).toList();
  if (tried.isEmpty) return (strict: null, lenient: null, attempted: 0);
  final alone = tried.where((r) => r.outcome == TaskOutcome.done).length;
  final any = tried.where((r) => r.completed).length;
  return (strict: alone / tried.length * 100, lenient: any / tried.length * 100, attempted: tried.length);
}

/// Mean time in ms, over successfully completed tasks only (done, alone or with help) that have a time.
double? meanTaskTimeMs(Iterable<TaskResult> rs) =>
    _mean([for (final r in rs) if (r.completed && r.timeMs != null) r.timeMs!]);

double? meanEase(Iterable<TaskResult> rs) => _mean([for (final r in rs) if (r.attempted && r.ease != null) r.ease!]);

/// Mean stuck level, 0 (not stuck) to 2 (very stuck).
double? meanStuck(Iterable<TaskResult> rs) => _mean([for (final r in rs) if (r.attempted && r.stuck != null) r.stuck!]);

/// Share (percent) of attempted tasks where the tester was not stuck at all.
double? notStuckShare(Iterable<TaskResult> rs) {
  final xs = [for (final r in rs) if (r.attempted && r.stuck != null) r.stuck!];
  return xs.isEmpty ? null : xs.where((s) => s == 0).length / xs.length * 100;
}

/// One heuristic-evaluation issue. [heuristic] is 1 to 10, [severity] 0 to 4.
class HeuristicIssue {
  final int heuristic;
  final String screen, text, recommendation;
  final int severity;
  const HeuristicIssue(this.heuristic, this.screen, this.text, this.severity, this.recommendation);

  Map<String, dynamic> toMap() =>
      {'heuristic': heuristic, 'screen': screen, 'text': text, 'severity': severity, 'recommendation': recommendation};

  /// A stored issue, read back. The Firestore rules can only afford to check the list's length, so an issue whose
  /// heuristic is not 1 to 10, whose severity is not 0 to 4 or that has no text is dropped, and the texts are cut to
  /// the app's limits (screen 20, text and recommendation 300 characters).
  static HeuristicIssue? fromMap(Object? m) {
    if (m is! Map) return null;
    final h = m['heuristic'], s = m['severity'];
    if (h is! int || h < 1 || h > 10 || s is! int || s < 0 || s > 4) return null;
    String t(Object? v, int max) => v is String ? (v.length > max ? v.substring(0, max) : v) : '';
    final text = t(m['text'], 300);
    if (text.isEmpty) return null;
    return HeuristicIssue(h, t(m['screen'], 20), text, s, t(m['recommendation'], 300));
  }
}

/// At most this many issues in one expert review (the Firestore rules allow no more).
const kMaxIssues = 30;

/// Per heuristic: how many issues, the mean and highest severity, and the issues worst first.
class HeuristicSummary {
  final int heuristic;
  final List<HeuristicIssue> issues; // worst first
  const HeuristicSummary(this.heuristic, this.issues);
  int get count => issues.length;
  double? get meanSeverity => _mean(issues.map((i) => i.severity));
  int? get maxSeverity => issues.isEmpty ? null : issues.first.severity;
}

/// Every issue sorted by severity, worst first (ties keep their order).
List<HeuristicIssue> issuesBySeverity(Iterable<HeuristicIssue> all) {
  final list = [...all].indexed.toList()..sort((a, b) => b.$2.severity != a.$2.severity ? b.$2.severity - a.$2.severity : a.$1 - b.$1);
  return [for (final (_, i) in list) i];
}

/// The ten heuristic summaries, 1 to 10.
List<HeuristicSummary> summariseHeuristics(Iterable<HeuristicIssue> all) {
  final sorted = issuesBySeverity(all);
  return [for (var h = 1; h <= 10; h++) HeuristicSummary(h, [for (final i in sorted) if (i.heuristic == h) i])];
}

/// One stored response (a userTesting document), read back for the results screen and the CSV.
class UtResponse {
  final Map<String, dynamic> data;
  final DateTime? createdAt;
  const UtResponse(this.data, [this.createdAt]);

  String get type => data['type'] as String? ?? '';
  String str(String k) => data[k] is String ? data[k] as String : '';
  List<int?> ints(String k) => [for (final v in (data[k] as List?) ?? const []) v is num ? v.toInt() : null];
  List<TaskResult> get tasks => [for (final t in (data['tasks'] as List?) ?? const []) ?TaskResult.fromMap(t)];
  List<HeuristicIssue> get issues => [for (final t in (data['issues'] as List?) ?? const []) ?HeuristicIssue.fromMap(t)];
  double? get sus => susScore(ints('sus'));
}

/// Filters for segmenting results: null means all.
class UtFilter {
  final String? group, role, ageGroup, watched;
  const UtFilter({this.group, this.role, this.ageGroup, this.watched});
  bool matches(UtResponse r) =>
      (group == null || r.str('group') == group) &&
      (role == null || r.str('role') == role) &&
      (ageGroup == null || r.str('ageGroup') == ageGroup) &&
      (watched == null || r.str('watched') == watched);
}

/// The researcher's numbers for a set of usability responses.
class UsabilitySummary {
  final List<UtResponse> responses;
  UsabilitySummary(Iterable<UtResponse> all) : responses = [for (final r in all) if (r.type == 'usability') r];

  // One response per person (the thank-you page sends one each): people can share a phone, so the code is not unique.
  int get participants => responses.length;
  double? get meanSus => _mean([for (final r in responses) ?r.sus]);
  PssuqScores get pssuq {
    double? m(double? Function(PssuqScores) f) => _mean([for (final r in responses) ?f(PssuqScores.of(r.ints('pssuq')))]);
    return PssuqScores(m((p) => p.overall), m((p) => p.sysUse), m((p) => p.infoQual), m((p) => p.interQual));
  }

  List<int?> get _allPsm1 => [for (final r in responses) ...r.ints('psm1')];
  double? get satisfaction => satisfactionMean(_allPsm1);
  double? get satisfactionPct => satisfactionPercent(_allPsm1);
  List<double?> statementMeans(String key, int n) =>
      [for (var i = 0; i < n; i++) satisfactionMean([for (final r in responses) r.ints(key).elementAtOrNull(i)])];
  List<TaskResult> task(int n) => [for (final r in responses) ...r.tasks.where((t) => t.task == n)];
  List<TaskResult> get allTasks => [for (final r in responses) ...r.tasks];
}

String _f(double? v, [int digits = 1]) => v == null ? '-' : v.toStringAsFixed(digits);
String _pct(double? v) => v == null ? '-' : '${v.toStringAsFixed(0)}%';
String _secs(double? ms) => ms == null ? '-' : '${(ms / 1000).toStringAsFixed(1)} s';

/// Table (a): Task | Completion rate | Mean time | Mean stuck level | Mean ease.
String taskTable(UsabilitySummary s, List<String> taskNames) {
  final b = StringBuffer('Task\tCompletion rate (strict / with help)\tMean time\tMean stuck level (0-2)\tMean ease (1-5)\n');
  for (var n = 1; n <= taskNames.length; n++) {
    final t = s.task(n);
    final c = completionRates(t);
    b.writeln('$n. ${taskNames[n - 1]}\t${_pct(c.strict)} / ${_pct(c.lenient)}\t${_secs(meanTaskTimeMs(t))}\t'
        '${_f(meanStuck(t), 2)}\t${_f(meanEase(t), 2)}');
  }
  return b.toString();
}

/// Table (b): Metric | Target | Result | Pass or Fail.
String metricTable(UsabilitySummary s) {
  String pass(double? v, double target) => v == null ? '-' : (v >= target ? 'Pass' : 'Fail');
  final sus = s.meanSus, sat = s.satisfaction, done = completionRates(s.allTasks).strict;
  return 'Metric\tTarget\tResult\tPass or Fail\n'
      'SUS score\t>= 70\t${_f(sus)}\t${pass(sus, kSusPass)}\n'
      'Satisfaction (mean of 5)\t>= 4.0\t${_f(sat, 2)} (${_pct(s.satisfactionPct)})\t${pass(sat, kSatisfactionTarget)}\n'
      'Task completion (without help)\t>= 80%\t${_pct(done)}\t${pass(done, kCompletionTarget)}\n';
}

/// Table (c): Heuristic | Issues found | Max severity | Main issue | Recommendation.
String heuristicTable(List<HeuristicSummary> hs, List<String> names) {
  final b = StringBuffer('Heuristic\tIssues found\tMax severity\tMain issue\tRecommendation\n');
  for (final h in hs) {
    final top = h.issues.firstOrNull;
    b.writeln('H${h.heuristic} ${names[h.heuristic - 1]}\t${h.count}\t${h.maxSeverity ?? '-'}\t'
        '${top?.text ?? '-'}\t${top == null || top.recommendation.isEmpty ? '-' : top.recommendation}');
  }
  return b.toString();
}

/// One CSV field, quoted when it has a comma, quote or line break.
String csvField(Object? v) {
  final s = v == null ? '' : '$v';
  return RegExp(r'[",\r\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
}

const _common = ['type', 'participantCode', 'createdAt', 'group', 'role', 'ageGroup', 'watched', 'appVersion', 'deviceModel'];

/// The raw rows: one per quick feedback and usability response, and one per heuristic issue (or "none" for an
/// evaluator who found none). Times in seconds.
String buildCsv(Iterable<UtResponse> all) {
  final header = [
    ..._common, 'source', 'rating', 'category', 'comment', //
    for (var t = 1; t <= 5; t++) ...['t${t}_outcome', 't${t}_timeS', 't${t}_stuck', 't${t}_ease', 't${t}_comment'],
    for (var i = 1; i <= 8; i++) 'psm1_$i',
    for (var i = 1; i <= 10; i++) 'sus_$i',
    for (var i = 1; i <= 16; i++) 'pssuq_$i',
    'susScore', 'satisfactionPct', 'pssuqOverall', 'sysUse', 'infoQual', 'interQual', 'liked', 'confusing', 'change',
    'focus', 'heuristic', 'screen', 'issue', 'severity', 'recommendation',
  ];
  final rows = <List<Object?>>[header];
  for (final r in all) {
    final base = [for (final k in _common) k == 'createdAt' ? r.createdAt?.toIso8601String() ?? '' : r.str(k)];
    final empty = List<Object?>.filled(header.length - base.length, '');
    if (r.type == 'heuristic') {
      final issues = r.issues;
      for (final i in issues.isEmpty ? [null] : issues) {
        final row = [...base, ...empty];
        void put(String k, Object? v) => row[header.indexOf(k)] = v;
        put('focus', r.str('focus'));
        put('heuristic', i?.heuristic);
        put('screen', i?.screen ?? 'none');
        put('issue', i?.text);
        put('severity', i?.severity);
        put('recommendation', i?.recommendation);
        rows.add(row);
      }
      continue;
    }
    final row = [...base, ...empty];
    void put(String k, Object? v) => row[header.indexOf(k)] = v;
    put('source', r.str('source'));
    put('rating', r.data['rating']);
    put('category', r.str('category'));
    put('comment', r.str('comment'));
    for (final t in r.tasks) {
      put('t${t.task}_outcome', t.outcome.name);
      put('t${t.task}_timeS', t.timeMs == null ? '' : (t.timeMs! / 1000).toStringAsFixed(1));
      put('t${t.task}_stuck', t.stuck);
      put('t${t.task}_ease', t.ease);
      put('t${t.task}_comment', t.comment);
    }
    for (final (k, n) in [('psm1', 8), ('sus', 10), ('pssuq', 16)]) {
      final xs = r.ints(k);
      for (var i = 0; i < n && i < xs.length; i++) {
        put('${k}_${i + 1}', k == 'pssuq' && xs[i] == 0 ? 'NA' : xs[i]);
      }
    }
    if (r.type == 'usability') {
      final p = PssuqScores.of(r.ints('pssuq'));
      put('susScore', r.sus);
      put('satisfactionPct', satisfactionPercent(r.ints('psm1'))?.toStringAsFixed(1));
      put('pssuqOverall', p.overall?.toStringAsFixed(2));
      put('sysUse', p.sysUse?.toStringAsFixed(2));
      put('infoQual', p.infoQual?.toStringAsFixed(2));
      put('interQual', p.interQual?.toStringAsFixed(2));
      put('liked', r.str('liked'));
      put('confusing', r.str('confusing'));
      put('change', r.str('change'));
    }
    rows.add(row);
  }
  return '${rows.map((r) => r.map(csvField).join(',')).join('\r\n')}\r\n';
}
