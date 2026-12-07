// Tests for monthly insights: the Dart stats, the once-a-day cache rule, the AI text or the stats alone when the AI
// is unavailable, and the smart card priority (a budget alert first).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ledger/insight_card.dart';
import 'package:keihi/screens/ledger/smart_card_slot.dart';
import 'package:keihi/services/insights.dart';
import 'package:keihi/theme/keihi_theme.dart';

final _now = DateTime(2026, 12, 20);
final _dec = DateTime(2026, 12);
final _all = [
  Txn(store: 'A', amount: 10, date: DateTime(2026, 12, 1), category: 'Food'),
  Txn(store: 'B', amount: 12, date: DateTime(2026, 12, 2), category: 'Food'),
  Txn(store: 'C', amount: 20, date: DateTime(2026, 12, 3), category: 'Transport'),
  Txn(store: 'Big TV', amount: 900, date: DateTime(2026, 12, 9), category: 'Shopping'),
  Txn(store: 'Nov', amount: 471, date: DateTime(2026, 11, 9), category: 'Food'),
];

void main() {
  test('stats: total, top category, change vs last month, biggest, spikes, days over the average', () {
    final s = MonthInsightStats.of(_all, _dec, _now);
    expect(s.count, 4);
    expect(s.total, 942);
    expect(s.topCategory?.category, 'Shopping');
    expect(s.changePercent, 100);
    expect(s.biggest?.store, 'Big TV');
    expect(s.spikes.map((t) => t.store), ['Big TV']);
    expect(s.daysOverAverage, 1); // only the 9th is above RM 47.10 a day
    expect(s.facts.first, 'You spent RM 942.00 on 4 receipts in December 2026.');
  });

  test('nothing last month: no change line', () {
    final s = MonthInsightStats.of(_all, DateTime(2026, 11), _now);
    expect(s.changePercent, isNull);
  });

  group('cache rule', () {
    const key = 'k1';
    test('no cache: write one', () => expect(shouldRegenerate(null, key, _now), isTrue));
    test('same numbers: keep it, whatever the day', () {
      final c = CachedInsight(sentences: const ['x'], suggestion: '', statsKey: key, generatedAt: DateTime(2026, 1, 1));
      expect(shouldRegenerate(c, key, _now), isFalse);
    });
    test('new numbers: once a day at most', () {
      final today = CachedInsight(sentences: const ['x'], suggestion: '', statsKey: 'old', generatedAt: _now);
      final yesterday = CachedInsight(sentences: const ['x'], suggestion: '', statsKey: 'old', generatedAt: DateTime(2026, 12, 19, 23));
      expect(shouldRegenerate(today, key, _now), isFalse);
      expect(shouldRegenerate(yesterday, key, _now), isTrue);
    });
  });

  group('loading', () {
    test('writes the AI text with generatedAt, and uses it next time without asking', () async {
      Map<String, dynamic>? stored;
      var calls = 0;
      Future<String?> ai(String _) async {
        calls++;
        return '{"sentences": ["One.", "Two.", "Three.", "Four."], "suggestion": "Plan big buys."}';
      }

      final first = await loadInsight(_all, _dec,
          read: () async => stored, write: (m) async => stored = m, now: _now, call: ai);
      expect(first.sentences, ['One.', 'Two.', 'Three.']);
      expect(first.suggestion, 'Plan big buys.');
      await Future<void>.delayed(Duration.zero);
      expect(stored?['generatedAt'], _now);
      final again = await loadInsight(_all, _dec, read: () async => stored, write: (m) async => stored = m, now: _now, call: ai);
      expect(again.sentences.first, 'One.');
      expect(calls, 1);
    });

    test('AI unavailable: the stats alone', () async {
      final r = await loadInsight(_all, _dec,
          read: () async => null, write: (_) async {}, now: _now, call: (_) async => throw const SocketException('offline'));
      expect(r.hasText, isFalse);
      expect(r.stats.total, 942);
    });

    test('only the facts are sent, no store ids or notes', () async {
      final t = Txn(id: 'doc9', store: 'X', amount: 5, date: DateTime(2026, 12, 5), category: 'Food', note: 'private');
      final facts = MonthInsightStats.of([t], _dec, _now).facts.join('\n');
      expect(facts.contains('doc9') || facts.contains('private'), isFalse);
    });
  });

  test('smart card priority: a budget alert first, then the insight (3 receipts or more, not closed)', () {
    final p = {
      'categoryBudgets': {'Shopping': 500}
    };
    expect(topBudgetAlert(p, _all, _now)?.category, 'Shopping');
    expect(showInsightCard({}, _all, _now), isTrue);
    expect(showInsightCard({'insightDismissed': '2026-12'}, _all, _now), isFalse);
    expect(showInsightCard({}, _all.take(2).toList(), _now), isFalse);
  });

  for (final b in Brightness.values) {
    testWidgets('insight card with and without AI text, largest text, every accent, ${b.name}', (t) async {
      final stats = MonthInsightStats.of(_all, _dec, _now);
      for (final accent in kThemeColors.values) {
        for (final insight in [
          MonthInsight(stats),
          MonthInsight(stats, sentences: const ['You spent more on shopping.', 'Food was steady.', 'One big TV.'], suggestion: 'Set a shopping budget.'),
        ]) {
          await t.pumpWidget(MaterialApp(
            theme: keihiTheme(accent, b),
            home: MediaQuery(
              data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2.6), disableAnimations: true),
              child: Scaffold(
                body: ListView(children: [
                  InsightSmartCard(all: _all, month: _dec, onOpen: () {}, onClose: () {}, load: (_, _) async => insight),
                ]),
              ),
            ),
          ));
          await t.pump();
          expect(t.takeException(), isNull);
        }
      }
      expect(find.text('Set a shopping budget.'), findsOneWidget);
    });
  }
}
