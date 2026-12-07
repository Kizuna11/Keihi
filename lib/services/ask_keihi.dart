// Ask Keihi: builds a compact, capped summary of the user's receipts in Dart and asks the AI chain to answer only from it.
import 'package:firebase_ai/firebase_ai.dart' show Schema;
import '../models/month_stats.dart';
import '../models/txn.dart';
import '../utils/format.dart';
import 'gemini_service.dart';
import 'model_chain.dart';

/// Why there is no answer. [offline] and [busy] can be retried; [error] too, but it may fail again.
enum AiProblem { offline, busy, error }

/// The friendly line for a problem, said by the worried mascot.
String aiProblemText(AiProblem p) => switch (p) {
      AiProblem.offline => "You seem to be offline. Connect to the internet and try again.",
      AiProblem.busy => "Keihi's AI is busy right now. Wait a moment and try again.",
      AiProblem.error => "Something went wrong while asking. Try again.",
    };

/// Sorts a failed chain into offline, busy or other.
AiProblem problemOf(ChainResult r) {
  final e = r.error.toLowerCase();
  if (['socket', 'host lookup', 'network', 'connection', 'unreachable', 'offline'].any(e.contains)) {
    return AiProblem.offline;
  }
  return r.allBusy ? AiProblem.busy : AiProblem.error;
}

/// An answer, or the problem that stopped it.
class AiReply {
  final String? text;
  final AiProblem? problem;
  const AiReply.ok(String this.text) : problem = null;
  const AiReply.failed(AiProblem this.problem) : text = null;
}

/// What the AI is told is the answer when the data doesn't hold it.
const kCantTell = "I can't tell from your receipts.";

/// The most data sent with one question, in characters (about 3,000 tokens).
const kAskDataLimit = 12000;

String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _rm(double v) => v.toStringAsFixed(2);

/// The user's receipts as compact text: totals per month and category (last 13 months), yearly totals, top
/// merchants, tax relief tagged this year and last, the biggest receipts, and the last 90 days as rows
/// (date | merchant | category | RM | tax tag). No email, ids, notes, photos or OCR text. Cut to [limit]
/// characters, dropping the oldest rows first.
String askKeihiData(List<Txn> all, DateTime now, {int limit = kAskDataLimit}) {
  final b = StringBuffer()
    ..writeln('Today: ${_d(now)}. All amounts are in RM.')
    ..writeln('Receipts saved: ${all.length}.');
  final thisMonth = monthOf(now);
  b.writeln('\nMonthly totals by category (newest first):');
  for (var i = 0; i < 13; i++) {
    final m = DateTime(thisMonth.year, thisMonth.month - i);
    final st = MonthStats(all, m, now);
    if (st.count == 0) continue;
    final cats = st.byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    b.writeln('${m.year}-${m.month.toString().padLeft(2, '0')}: total ${_rm(st.total)} (${st.count} receipts); '
        '${cats.map((e) => '${e.key} ${_rm(e.value)}').join('; ')}');
  }
  for (final y in [now.year, now.year - 1]) {
    final inYear = all.where((t) => t.date.year == y).toList();
    if (inYear.isEmpty) continue;
    final byCat = <String, double>{};
    for (final t in inYear) {
      byCat[t.category] = (byCat[t.category] ?? 0) + t.amount;
    }
    final total = inYear.fold<double>(0, (a, t) => a + t.amount);
    b.writeln('Year $y: total ${_rm(total)} (${inYear.length} receipts); '
        '${(byCat.entries.toList()..sort((a, c) => c.value.compareTo(a.value))).map((e) => '${e.key} ${_rm(e.value)}').join('; ')}');
  }
  final year = all.where((t) => !t.date.isBefore(DateTime(now.year - 1, now.month, now.day))).toList();
  final merchants = <String, ({double total, int n})>{};
  for (final t in year) {
    final k = storeLabel(t.store);
    final m = merchants[k];
    merchants[k] = (total: (m?.total ?? 0) + t.amount, n: (m?.n ?? 0) + 1);
  }
  final top = merchants.entries.toList()..sort((a, c) => c.value.total.compareTo(a.value.total));
  if (top.isNotEmpty) {
    b.writeln('\nTop merchants, last 12 months: '
        '${top.take(10).map((e) => '${e.key} ${_rm(e.value.total)} (${e.value.n})').join('; ')}');
  }
  for (final y in [now.year, now.year - 1]) {
    final rows = [
      for (final t in all)
        if (t.date.year == y)
          for (final i in t.items)
            if (i.relief.isNotEmpty) (t, i),
    ];
    if (rows.isEmpty) continue;
    final byRelief = <String, double>{};
    for (final (t, i) in rows) {
      byRelief[i.relief] = (byRelief[i.relief] ?? 0) + t.rmOf(i);
    }
    b.writeln('\nTax relief tagged in $y: ${byRelief.entries.map((e) => '${e.key} ${_rm(e.value)}').join('; ')}');
    for (final (t, i) in rows.take(40)) {
      b.writeln('  ${_d(t.date)} | ${storeLabel(t.store)} | ${i.name} | ${_rm(t.rmOf(i))} | ${i.relief}');
    }
  }
  final biggest = [...all]..sort((a, c) => c.amount.compareTo(a.amount));
  if (biggest.isNotEmpty) {
    b.writeln('\nBiggest receipts ever:');
    for (final t in biggest.take(5)) {
      b.writeln('  ${_d(t.date)} | ${storeLabel(t.store)} | ${t.category} | ${_rm(t.amount)}');
    }
  }
  final head = b.toString();
  final since = now.subtract(const Duration(days: 90));
  final recent = all.where((t) => !t.date.isBefore(DateTime(since.year, since.month, since.day))).toList()
    ..sort((a, c) => c.date.compareTo(a.date));
  final rows = StringBuffer('\nReceipts in the last 90 days (date | merchant | category | RM | tax tag):\n');
  var left = 0;
  for (final (i, t) in recent.indexed) {
    final tags = {for (final it in t.items) if (it.relief.isNotEmpty) it.relief}.join(', ');
    final line = '${_d(t.date)} | ${storeLabel(t.store)} | ${t.category} | ${_rm(t.amount)} | ${tags.isEmpty ? '-' : tags}\n';
    if (head.length + rows.length + line.length > limit - 60) {
      left = recent.length - i;
      break;
    }
    rows.write(line);
  }
  if (left > 0) rows.writeln('($left older rows left out to keep this short.)');
  final out = head + (recent.isEmpty ? '\nNo receipts in the last 90 days.\n' : rows.toString());
  return out.length > limit ? out.substring(0, limit) : out;
}

const _instructions = '''
You are Keihi, a friendly receipt and expense assistant in a Malaysian app. You answer the user's question about their
own spending using ONLY the data given in the message. Rules:
- Never guess or use outside knowledge about the user. If the data does not contain the answer, reply exactly:
  "$kCantTell"
- Answer in short, plain language: one to three sentences. Use RM with 2 decimals, e.g. "RM 120.50".
- "Last month" and "this month" are relative to "Today" in the data.
- Do the arithmetic carefully from the numbers given; the monthly and yearly totals are already computed for you.
- Tax relief: only mention items tagged in the data, and say it is a guide, not tax advice, if asked what to claim.
- Do not give financial, legal or tax advice beyond describing the data.''';

/// Asks one question about [all]. [call] replaces the real AI model in tests.
Future<AiReply> askKeihi(String question, List<Txn> all, {DateTime? now, ModelCall? call}) async {
  final data = askKeihiData(all, now ?? DateTime.now());
  final r = await GeminiService.askJson(
    feature: 'ask',
    instructions: _instructions,
    prompt: 'DATA:\n$data\nQUESTION: ${question.trim()}',
    schema: Schema.object(properties: {'answer': Schema.string()}),
    call: call,
  );
  if (!r.ok) return AiReply.failed(problemOf(r));
  final a = (r.json!['answer'] ?? '').toString().trim();
  return a.isEmpty ? const AiReply.ok(kCantTell) : AiReply.ok(a);
}

/// The suggested questions shown before the first one.
const kAskSuggestions = [
  'How much did I spend on food last month?',
  'Which receipts could I claim for tax this year?',
  'What was my biggest expense?',
];
