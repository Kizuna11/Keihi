// Widget tests for the Ledger header (BudgetCard): same totals and budget texts as before, in light and dark.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';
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
      expect(find.text('RM 80.50'), findsOneWidget);
      expect(find.text('2 receipts'), findsOneWidget);
      expect(find.text('RM 19.50 left'), findsOneWidget);
      expect(find.text('Budget RM 100.00'), findsOneWidget);
    });
  }

  testWidgets('over budget', (t) async {
    await t.pumpWidget(_wrap(50, Brightness.light));
    expect(find.text('RM 30.50 over budget'), findsOneWidget);
  });

  testWidgets('largest font size (2x): no overflow', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3; // a 360 dp wide phone
    addTearDown(t.view.reset);
    await t.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
        child: _wrap(100, Brightness.light)));
    expect(t.takeException(), isNull);
    expect(find.text('RM 19.50 left'), findsOneWidget);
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
    expect(find.text('Set a monthly budget'), findsOneWidget);
  });
}
