// UC06 (AI feedback): counts the users' thumbs up / down on AI results per model, for the report. Counts only.
import '../models/txn.dart';

/// The thumbs up ('good') and down ('bad') given to one AI source.
class FeedbackCount {
  final int good, bad;
  const FeedbackCount({this.good = 0, this.bad = 0});

  FeedbackCount add(String feedback) => switch (feedback) {
        'good' => FeedbackCount(good: good + 1, bad: bad),
        'bad' => FeedbackCount(good: good, bad: bad + 1),
        _ => this,
      };

  @override
  bool operator ==(Object other) => other is FeedbackCount && other.good == good && other.bad == bad;

  @override
  int get hashCode => Object.hash(good, bad);

  @override
  String toString() => 'good $good, bad $bad';
}

/// Feedback counts per AI source (the model name, or 'fallback'), sorted by source. Transactions without
/// feedback are skipped; feedback without a source is counted under 'unknown'.
Map<String, FeedbackCount> countFeedback(Iterable<Txn> txns) {
  final counts = <String, FeedbackCount>{};
  for (final t in txns) {
    if (t.aiFeedback != 'good' && t.aiFeedback != 'bad') continue;
    final source = t.aiSource.isEmpty ? 'unknown' : t.aiSource;
    counts[source] = (counts[source] ?? const FeedbackCount()).add(t.aiFeedback);
  }
  return {for (final k in counts.keys.toList()..sort()) k: counts[k]!};
}
