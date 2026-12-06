// Tests for the tax relief cards: the progress ring maths, and the cards showing the same totals as the plain list.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ledger/relief_page.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/relief_card.dart';

const _rules = ReliefRules(year: 2026, source: 'test', reliefs: [
  Relief('Lifestyle', 2500, 'Books, gadgets, internet'),
  Relief('Sports', 1000, 'Sports equipment'),
  Relief('Medical', 10000, 'Medical bills'),
]);

final _txns = [
  Txn(store: 'MPH', amount: 80, date: DateTime(2026, 3, 2), category: 'Shopping', items: const [
    TxnItem(name: 'Novel', price: 45.90, relief: 'Lifestyle'),
    TxnItem(name: 'Snack', price: 4.10),
  ]),
  Txn(store: 'Decathlon', amount: 1200, date: DateTime(2026, 5, 9), category: 'Shopping', items: const [
    TxnItem(name: 'Racket', price: 850, relief: 'Sports'),
    TxnItem(name: 'Shoes', price: 350, relief: 'Sports'),
  ]),
];

Widget _wrap(bool cards, {double scale = 1, Brightness b = Brightness.light}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: Scaffold(
          body: ReliefOverview(rules: _rules, year: 2026, items: reliefItemsByKey(_txns, 2026), cards: cards)),
    );

void main() {
  group('progress ring maths', () {
    test('part used', () {
      const p = ReliefProgress(625, 2500);
      expect(p.fraction, 0.25);
      expect(p.percent, 25);
      expect(p.left, 1875);
      expect(p.over, isFalse);
      expect(p.full, isFalse);
    });
    test('exactly at the limit', () {
      const p = ReliefProgress(1000, 1000);
      expect(p.fraction, 1);
      expect(p.left, 0);
      expect(p.full, isTrue);
      expect(p.over, isFalse);
    });
    test('over the limit: ring stays full, shows how much over', () {
      const p = ReliefProgress(1200, 1000);
      expect(p.fraction, 1);
      expect(p.percent, 100);
      expect(p.left, 0);
      expect(p.over, isTrue);
      expect(p.overBy, 200);
    });
    test('nothing used', () {
      const p = ReliefProgress(0, 2500);
      expect(p.fraction, 0);
      expect(p.left, 2500);
      expect(p.full, isFalse);
    });
    test('zero limit does not divide by zero', () {
      expect(const ReliefProgress(0, 0).fraction, 0);
      expect(const ReliefProgress(10, 0).fraction, 1);
      expect(const ReliefProgress(10, 0).over, isTrue);
    });
  });

  testWidgets('cards show the same totals as the plain list', (t) async {
    // Plain list: one "used / limit" line per relief (ReliefBar).
    await t.pumpWidget(_wrap(false));
    final fromList = [
      for (final w in t.widgetList<Text>(find.textContaining(' / RM'))) w.data!,
    ];
    expect(fromList, ['RM 45.90 / RM 2500.00', 'RM 1200.00 / RM 1000.00', 'RM 0.00 / RM 10000.00']);

    // Cards: swipe through every page and collect the same line.
    await t.pumpWidget(_wrap(true));
    final fromCards = <String>[];
    for (var i = 0; i < _rules.reliefs.length; i++) {
      fromCards.add(t.widget<Text>(find.textContaining(' / RM').hitTestable()).data!);
      await t.drag(find.byType(PageView), const Offset(-500, 0));
      await t.pumpAndSettle();
    }
    expect(fromCards, fromList);
  });

  testWidgets('a relief with nothing tagged still has a card', (t) async {
    await t.pumpWidget(_wrap(true));
    for (var i = 0; i < 2; i++) {
      await t.drag(find.byType(PageView), const Offset(-500, 0));
      await t.pumpAndSettle();
    }
    expect(find.text('Medical').hitTestable(), findsOneWidget);
    expect(find.text('No items tagged yet.'), findsOneWidget);
    expect(find.text('RM 10000.00 left'), findsOneWidget);
  });

  testWidgets('over the limit: says by how much, and lists the items', (t) async {
    await t.pumpWidget(_wrap(true));
    await t.drag(find.byType(PageView), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect(find.text('RM 200.00 over the limit'), findsOneWidget);
    expect(find.text('Racket'), findsOneWidget);
    expect(find.text('Decathlon • 9 May 2026'), findsWidgets);
  });

  testWidgets('largest font size, dark mode: no overflow', (t) async {
    await t.pumpWidget(_wrap(true, scale: 2, b: Brightness.dark));
    expect(t.takeException(), isNull);
  });
}
