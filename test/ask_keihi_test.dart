// Tests for Ask Keihi: the compact data (totals, 90-day rows, the size cap, nothing personal), the prompt sent to the
// chain, offline / busy / error handling, and the chat (suggestions, answer, Retry, Clear).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ask/ask_keihi_page.dart';
import 'package:keihi/services/ask_keihi.dart';
import 'package:keihi/services/model_chain.dart';
import 'package:keihi/theme/keihi_theme.dart';

final _now = DateTime(2026, 12, 7);
final _all = [
  Txn(store: 'TESCO EXTRA', amount: 120.5, date: DateTime(2026, 11, 20), category: 'Food', note: 'secret note'),
  Txn(store: 'Shell', amount: 40, date: DateTime(2026, 12, 2), category: 'Transport'),
  Txn(store: 'Decathlon', amount: 1200, date: DateTime(2026, 5, 9), category: 'Shopping', items: const [
    TxnItem(name: 'Racket', price: 850, relief: 'Sports'),
  ]),
];

void main() {
  group('data', () {
    test('monthly totals, top merchants, tax tags, biggest receipts and the 90-day rows', () {
      final d = askKeihiData(_all, _now);
      expect(d, contains('Today: 2026-12-07'));
      expect(d, contains('2026-11: total 120.50 (1 receipts); Food 120.50'));
      expect(d, contains('Tax relief tagged in 2026: Sports 850.00'));
      expect(d, contains('2026-05-09 | Decathlon | Shopping | 1200.00'));
      expect(d, contains('2026-12-02 | Shell | Transport | 40.00 | -'));
      expect(d, contains('Tesco Extra'), reason: 'merchant names as shown in the app');
    });

    test('nothing personal: no notes, ids, emails or OCR text', () {
      final t = Txn(
          id: 'doc123', store: 'A', amount: 1, date: _now, category: 'Food', note: 'my note', rawText: 'CARD 1234 5678');
      final d = askKeihiData([t], _now);
      for (final s in ['doc123', 'my note', 'CARD 1234', '@']) {
        expect(d.contains(s), isFalse, reason: s);
      }
    });

    test('capped: older rows are dropped first and counted', () {
      final many = [
        for (var i = 0; i < 600; i++)
          Txn(store: 'Store number $i', amount: i + 0.5, date: _now.subtract(Duration(days: i % 80)), category: 'Food'),
      ];
      final d = askKeihiData(many, _now, limit: 4000);
      expect(d.length, lessThanOrEqualTo(4000));
      expect(d, contains('older rows left out'));
    });
  });

  group('asking', () {
    test('only the data and the question are sent; the answer comes back', () async {
      String? sent;
      final r = await askKeihi('What was my biggest expense?', _all, now: _now, call: (model) async {
        sent = model;
        return '{"answer": "Your biggest expense was RM 1200.00 at Decathlon."}';
      });
      expect(r.text, 'Your biggest expense was RM 1200.00 at Decathlon.');
      expect(sent, isNotNull);
    });

    test('an empty answer becomes "I can\'t tell from your receipts."', () async {
      final r = await askKeihi('?', _all, now: _now, call: (_) async => '{"answer": ""}');
      expect(r.text, kCantTell);
    });

    test('offline and other errors are told apart', () {
      expect(problemOf(const ChainResult.failed(allBusy: false, error: 'SocketException: Failed host lookup')),
          AiProblem.offline);
      expect(problemOf(const ChainResult.failed(allBusy: true, error: 'The AI quota is used up for now.')), AiProblem.busy);
      expect(problemOf(const ChainResult.failed(allBusy: false, error: 'bad request')), AiProblem.error);
    });

    test('a network failure gives the offline message', () async {
      final r = await askKeihi('x', _all, now: _now, call: (_) async => throw const SocketException('Failed host lookup'));
      expect(r.problem, AiProblem.offline);
      expect(aiProblemText(r.problem!), contains('offline'));
    });
  });

  Widget chat(Future<AiReply> Function(String, List<Txn>) ask, {double scale = 1, Color accent = KeihiColors.yellow, Brightness b = Brightness.light}) =>
      MaterialApp(
        theme: keihiTheme(accent, b),
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale), disableAnimations: true),
          child: AskKeihiView(txns: _all, ask: ask),
        ),
      );

  testWidgets('suggestions, an answer, then Clear', (t) async {
    await t.pumpWidget(chat((q, _) async => const AiReply.ok('You spent RM 120.50 on Food last month.')));
    for (final q in kAskSuggestions) {
      expect(find.text(q), findsOneWidget);
    }
    await t.tap(find.text(kAskSuggestions.first));
    await t.pump();
    await t.pump();
    expect(find.text('You spent RM 120.50 on Food last month.'), findsOneWidget);
    expect(find.text(kAskSuggestions[1]), findsNothing, reason: 'suggestions only before the first question');
    await t.tap(find.text('Clear'));
    await t.pump();
    expect(find.text(kAskSuggestions[1]), findsOneWidget);
  });

  testWidgets('a problem shows the worried mascot message and Retry asks again', (t) async {
    var calls = 0;
    await t.pumpWidget(chat((q, _) async => ++calls == 1 ? const AiReply.failed(AiProblem.busy) : const AiReply.ok('RM 40.00.')));
    await t.enterText(find.byType(TextField), 'How much on transport?');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump();
    await t.pump();
    expect(find.text(aiProblemText(AiProblem.busy)), findsOneWidget);
    await t.tap(find.text('Retry'));
    await t.pump();
    await t.pump();
    expect(find.text('RM 40.00.'), findsOneWidget);
    expect(find.text(aiProblemText(AiProblem.busy)), findsNothing);
    expect(find.text('How much on transport?'), findsOneWidget, reason: 'the question is not repeated');
  });

  for (final b in Brightness.values) {
    testWidgets('chat at the largest text, every accent, ${b.name}: no overflow', (t) async {
      for (final accent in kThemeColors.values) {
        await t.pumpWidget(const SizedBox()); // a fresh chat each time
        await t.pumpWidget(chat((q, _) async => const AiReply.ok(kCantTell), scale: 2.6, accent: accent, b: b));
        await t.scrollUntilVisible(find.text(kAskSuggestions.last), 150, scrollable: find.byType(Scrollable).first);
        await t.tap(find.text(kAskSuggestions.last));
        await t.pump();
        await t.pump();
        expect(t.takeException(), isNull);
      }
    });
  }
}
