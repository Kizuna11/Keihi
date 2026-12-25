// Widget tests for the Ledger header (BudgetCard, count-up, budget ring) and quick actions: same totals and texts as before.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';
import 'package:keihi/widgets/count_up.dart';
import 'package:keihi/widgets/quick_actions.dart';
import 'package:keihi/widgets/stat_card.dart';

final _now = DateTime(2026, 12, 6);
final _txns = [
  Txn(store: 'Mydin', amount: 30.50, date: DateTime(2026, 12, 2), category: 'Food'),
  Txn(store: 'Petronas', amount: 50, date: DateTime(2026, 12, 5), category: 'Transport'),
  Txn(store: 'Old', amount: 99, date: DateTime(2026, 11, 30), category: 'Food'), // another month
];

Widget _wrap(double budget, Brightness b) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: Scaffold(
        body: BudgetCard(
            st: MonthStats(_txns, DateTime(2026, 12), _now), budget: budget, onSetBudget: () {}, onTap: () {}),
      ),
    );

void main() {
  for (final b in Brightness.values) {
    testWidgets('${b.name}: month total, receipt count and amount left', (t) async {
      await t.pumpWidget(_wrap(100, b));
      await t.pumpAndSettle(); // the total counts up
      expect(find.text('RM 80.50'), findsOneWidget);
      expect(find.text('81%'), findsOneWidget); // budget ring
      expect(find.text('2 receipts'), findsOneWidget);
      expect(find.text('RM 19.50 / RM 100.00', findRichText: true), findsOneWidget);
      expect(find.bySemanticsLabel('RM 19.50 left of RM 100.00 budget'), findsOneWidget);
    });
  }

  testWidgets('over budget', (t) async {
    await t.pumpWidget(_wrap(50, Brightness.light));
    await t.pumpAndSettle();
    expect(find.text('RM 30.50 over / RM 50.00', findRichText: true), findsOneWidget);
    expect(find.text('161%'), findsOneWidget);
  });

  testWidgets('largest font size (2x): no overflow', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3; // a 360 dp wide phone
    addTearDown(t.view.reset);
    await t.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
        child: _wrap(100, Brightness.light)));
    expect(t.takeException(), isNull);
    expect(find.text('RM 19.50 / RM 100.00', findRichText: true), findsOneWidget);
  });

  testWidgets('stat tiles at the largest font size: no overflow, same numbers', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.dark),
        home: MediaQuery(
            data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
            child: Scaffold(body: SingleChildScrollView(child: StatGrid(MonthStats(_txns, DateTime(2026, 12), _now)))))));
    expect(t.takeException(), isNull);
    expect(find.text('Daily average'), findsOneWidget);
    expect(find.text('RM 13.42'), findsOneWidget); // 80.50 over 6 days
  });

  testWidgets('no budget: offers to set one', (t) async {
    await t.pumpWidget(_wrap(0, Brightness.light));
    expect(find.text('Set a budget'), findsOneWidget);
  });

  group('count-up', () {
    Widget wrap(double v, {bool reduceMotion = false}) => MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduceMotion), child: Scaffold(body: CountUpMoney(v))));

    testWidgets('counts up to the total; screen readers hear the final amount throughout', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(wrap(80.5));
      expect(find.bySemanticsLabel('RM 80.50'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 150));
      final mid = t.widget<Text>(find.byType(Text)).data!;
      expect(mid, isNot('RM 80.50'));
      expect(mid, isNot('RM 0.00'));
      await t.pumpAndSettle();
      expect(find.text('RM 80.50'), findsOneWidget);
      // A new receipt: counts on from the old total, not from zero.
      await t.pumpWidget(wrap(100));
      await t.pump(const Duration(milliseconds: 1));
      final next = double.parse(t.widget<Text>(find.byType(Text)).data!.substring(3));
      expect(next, greaterThanOrEqualTo(80.5));
      await t.pumpAndSettle();
      expect(find.text('RM 100.00'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('with "reduce animations" on, the total shows at once', (t) async {
      await t.pumpWidget(wrap(80.5, reduceMotion: true));
      await t.pump();
      expect(find.text('RM 80.50'), findsOneWidget);
      expect(t.hasRunningAnimations, isFalse);
    });
  });

  test('budget ring percentage: part used, over budget, no budget', () {
    expect(BudgetRing.percent(80.5, 100), 81);
    expect(BudgetRing.percent(80.5, 50), 161);
    expect(BudgetRing.percent(10, 0), 0);
  });

  testWidgets('quick actions: four labelled tiles, at least 48 dp, each opens its screen', (t) async {
    final opened = <String>[];
    await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: Scaffold(
            body: QuickActions([
          for (final l in ['Budget', 'Add expense', 'Tax relief', 'All transactions'])
            QuickAction(Icons.circle, l, () => opened.add(l)),
        ]))));
    for (final l in ['Budget', 'Add expense', 'Tax relief', 'All transactions']) {
      await t.tap(find.text(l));
      final size = t.getSize(find.ancestor(of: find.text(l), matching: find.byType(InkWell)));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    expect(opened, ['Budget', 'Add expense', 'Tax relief', 'All transactions']);
  });

  testWidgets('quick actions at the largest font size, 360 dp wide: no overflow', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.dark),
        home: MediaQuery(
            data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
            child: Scaffold(
                body: QuickActions([
              for (final l in ['Currency', 'Add expense', 'Tax relief', 'Short test'])
                QuickAction(Icons.circle, l, () {}),
            ])))));
    expect(t.takeException(), isNull);
  });

  test("the Ledger's four quick tiles go to four different places, none of them the Scan tab", () {
    expect(ledgerQuickActions, hasLength(4));
    expect({for (final a in ledgerQuickActions) a.$1}, hasLength(4), reason: 'distinct destinations');
    expect({for (final a in ledgerQuickActions) a.$3}, hasLength(4), reason: 'distinct labels');
    expect({for (final a in ledgerQuickActions) a.$2}, hasLength(4), reason: 'distinct icons');
    expect([for (final a in ledgerQuickActions) a.$3], isNot(contains('Scan')));
    expect([for (final a in ledgerQuickActions) a.$1], isNot(contains(LedgerDestination.askKeihi)),
        reason: 'the Ask Keihi bar is already on the sheet');
  });

  test('no tile repeats a control already on the Ledger ("See all" opens the transactions)', () {
    expect([for (final a in ledgerQuickActions) a.$3], ['Currency', 'Add expense', 'Tax relief', 'Short test']);
    expect([for (final a in ledgerQuickActions) a.$1], [
      LedgerDestination.currency,
      LedgerDestination.addExpense,
      LedgerDestination.taxRelief,
      LedgerDestination.shortTest,
    ], reason: 'four different places; the budget opens from the ring and the Budget line');
    expect(LedgerDestination.values.map((d) => d.name), isNot(contains('transactions')));
  });
}
