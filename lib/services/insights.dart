// Monthly insights: Dart computes a month's stats; the AI chain writes 3 short sentences and a suggestion from them, cached per month.
import 'package:firebase_ai/firebase_ai.dart' show Schema;
import '../models/month_stats.dart';
import '../models/txn.dart';
import '../utils/format.dart';
import 'gemini_service.dart';
import 'model_chain.dart';

/// The numbers behind an insight, all computed here (never by the AI).
class MonthInsightStats {
  final DateTime month;
  final int count;
  final double total, previousTotal;
  final ({String category, double amount})? topCategory;
  final Txn? biggest;
  final int daysOverAverage;
  final double dailyAverage;

  /// Receipts at least 3 times the month's median receipt and RM 50 or more.
  final List<Txn> spikes;

  const MonthInsightStats({
    required this.month,
    required this.count,
    required this.total,
    required this.previousTotal,
    required this.topCategory,
    required this.biggest,
    required this.daysOverAverage,
    required this.dailyAverage,
    required this.spikes,
  });

  factory MonthInsightStats.of(List<Txn> all, DateTime month, DateTime now) {
    final st = MonthStats(all, month, now);
    final prev = MonthStats(all, DateTime(month.year, month.month - 1), now);
    final cats = st.byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final amounts = [for (final t in st.txns) t.amount]..sort();
    final median = amounts.isEmpty ? 0.0 : amounts[amounts.length ~/ 2];
    final biggest = st.txns.isEmpty ? null : st.txns.reduce((a, b) => b.amount > a.amount ? b : a);
    final daysSoFar = st.isCurrent ? now.day : st.daily.length;
    return MonthInsightStats(
      month: month,
      count: st.count,
      total: st.total,
      previousTotal: prev.total,
      topCategory: cats.isEmpty ? null : (category: cats.first.key, amount: cats.first.value),
      biggest: biggest,
      dailyAverage: st.dailyAvg,
      daysOverAverage: st.daily.take(daysSoFar).where((d) => d > st.dailyAvg && d > 0).length,
      spikes: st.count < 3 ? const [] : [for (final t in st.txns) if (t.amount >= 50 && t.amount >= median * 3) t],
    );
  }

  /// Change against last month in percent, or null when last month had nothing.
  int? get changePercent => previousTotal <= 0 ? null : ((total - previousTotal) / previousTotal * 100).round();

  /// Plain lines for the screen when there is no AI text (and the data sent to the AI).
  List<String> get facts => [
        'You spent ${formatMoney(total)} on ${plural(count, 'receipt')} in ${monthLabel(month)}.',
        if (topCategory case final c?) 'Top category: ${c.category}, ${formatMoney(c.amount)}.',
        if (changePercent case final p?)
          p == 0
              ? 'About the same as last month.'
              : '${p.abs()}% ${p > 0 ? 'more' : 'less'} than last month (${formatMoney(previousTotal)}).',
        if (biggest case final b?) 'Biggest receipt: ${storeLabel(b.store)}, ${formatMoney(b.amount)} on ${formatDay(b.date)}.',
        if (daysOverAverage > 0)
          '${plural(daysOverAverage, 'day')} above your daily average of ${formatMoney(dailyAverage)}.',
        if (spikes.isNotEmpty)
          'Unusually large: ${spikes.take(3).map((t) => '${storeLabel(t.store)} ${formatMoney(t.amount)}').join(', ')}.',
      ];

  /// Changes whenever the numbers change, so a cached text that no longer fits is redone (at most once a day).
  String get key => facts.join('|');
}

/// An insight: the stats, and the AI's sentences and suggestion when it could write them.
class MonthInsight {
  final MonthInsightStats stats;
  final List<String> sentences; // empty when the AI was unavailable
  final String suggestion;
  const MonthInsight(this.stats, {this.sentences = const [], this.suggestion = ''});

  bool get hasText => sentences.isNotEmpty;
}

/// A cached text in users/{uid}/insights/{yyyy-MM}: {sentences, suggestion, statsKey, generatedAt}.
class CachedInsight {
  final List<String> sentences;
  final String suggestion, statsKey;
  final DateTime? generatedAt;
  const CachedInsight({required this.sentences, required this.suggestion, required this.statsKey, this.generatedAt});

  static CachedInsight? fromMap(Map<String, dynamic>? m) {
    if (m == null || m['sentences'] is! List) return null;
    final at = m['generatedAt'];
    DateTime? when;
    try {
      when = at is DateTime ? at : (at == null ? null : (at as dynamic).toDate() as DateTime);
    } catch (_) {}
    return CachedInsight(
      sentences: [for (final s in m['sentences'] as List) s.toString()],
      suggestion: (m['suggestion'] ?? '').toString(),
      statsKey: (m['statsKey'] ?? '').toString(),
      generatedAt: when,
    );
  }

  Map<String, dynamic> toMap(DateTime now) =>
      {'sentences': sentences, 'suggestion': suggestion, 'statsKey': statsKey, 'generatedAt': now};
}

/// Use the cache when it fits the numbers, or when it was written today (at most one AI call a day per month).
bool shouldRegenerate(CachedInsight? cached, String statsKey, DateTime now) {
  if (cached == null) return true;
  if (cached.statsKey == statsKey) return false;
  final at = cached.generatedAt;
  return at == null || !(at.year == now.year && at.month == now.month && at.day == now.day);
}

const _instructions = '''
You write a short monthly spending insight for a Malaysian expense app. Use ONLY the facts given. Write exactly 3 short
sentences in plain, friendly language (each under 25 words), with RM amounts as given, and one practical suggestion
(under 25 words) that follows from the facts. No financial, legal or tax advice, no guessing, no new numbers.''';

/// Asks the AI chain to write the text for [stats]. Null when no model could (offline, busy, error).
Future<({List<String> sentences, String suggestion})?> writeInsight(MonthInsightStats stats, {ModelCall? call}) async {
  final r = await GeminiService.askJson(
    feature: 'insight',
    instructions: _instructions,
    prompt: 'FACTS for ${monthLabel(stats.month)}:\n${stats.facts.map((f) => '- $f').join('\n')}',
    schema: Schema.object(properties: {
      'sentences': Schema.array(items: Schema.string()),
      'suggestion': Schema.string(),
    }),
    call: call,
  );
  if (!r.ok) return null;
  final s = [for (final x in (r.json!['sentences'] as List? ?? const [])) x.toString().trim()]..removeWhere((x) => x.isEmpty);
  if (s.isEmpty) return null;
  return (sentences: s.take(3).toList(), suggestion: (r.json!['suggestion'] ?? '').toString().trim());
}

/// The insight for [month]: the cached text when it can be used, else a new one written and saved, else the stats
/// alone. [read] and [write] are the insights document (Repo in the app, fakes in tests).
Future<MonthInsight> loadInsight(List<Txn> all, DateTime month,
    {required Future<Map<String, dynamic>?> Function() read,
    required Future<void> Function(Map<String, dynamic>) write,
    DateTime? now,
    ModelCall? call}) async {
  final at = now ?? DateTime.now();
  final stats = MonthInsightStats.of(all, month, at);
  CachedInsight? cached;
  try {
    cached = CachedInsight.fromMap(await read());
  } catch (_) {}
  if (!shouldRegenerate(cached, stats.key, at)) {
    return MonthInsight(stats, sentences: cached!.sentences, suggestion: cached.suggestion);
  }
  final text = await writeInsight(stats, call: call);
  if (text == null) {
    // The AI is unavailable: an older text for this month is still better than none.
    return cached == null ? MonthInsight(stats) : MonthInsight(stats, sentences: cached.sentences, suggestion: cached.suggestion);
  }
  final next = CachedInsight(sentences: text.sentences, suggestion: text.suggestion, statsKey: stats.key);
  // Not awaited: it syncs when online and never holds up the card.
  write(next.toMap(at)).catchError((_) {});
  return MonthInsight(stats, sentences: text.sentences, suggestion: text.suggestion);
}
