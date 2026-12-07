// Tests for category budgets: reading the optional field, the 80% / 100% alerts (once each per month), the Budgets
// form values, and the alert card at the largest text size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/budgets.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ledger/smart_card_slot.dart';
import 'package:keihi/screens/profile/budgets_page.dart';
import 'package:keihi/theme/keihi_theme.dart';

final _now = DateTime(2026, 12, 15);
List<Txn> _txns(double food) => [
      Txn(store: 'A', amount: food, date: DateTime(2026, 12, 3), category: 'Food'),
      Txn(store: 'B', amount: 40, date: DateTime(2026, 12, 4), category: 'Transport'),
      Txn(store: 'Old', amount: 999, date: DateTime(2026, 11, 4), category: 'Food'), // last month: not counted
    ];

void main() {
  group('category budgets field', () {
    test('missing or malformed means no category budgets (older profiles unchanged)', () {
      expect(categoryBudgetsOf(null), isEmpty);
      expect(categoryBudgetsOf({}), isEmpty);
      expect(categoryBudgetsOf({'categoryBudgets': 'x'}), isEmpty);
      expect(categoryBudgetsOf({'categoryBudgets': {'Food': 500, 'Bad': 'x', 'Zero': 0}}), {'Food': 500.0});
    });

    test('month key', () => expect(monthKey(DateTime(2026, 3)), '2026-03'));
  });

  group('alerts', () {
    test('none under 80%, 80% from 80%, 100% from 100%, fullest first', () {
      expect(budgetAlerts(budgets: {'Food': 100}, spent: {'Food': 79.99}), isEmpty);
      expect(budgetAlerts(budgets: {'Food': 100}, spent: {'Food': 80}).single.threshold, 80);
      final both = budgetAlerts(budgets: {'Food': 100, 'Transport': 50}, spent: {'Food': 85, 'Transport': 60});
      expect(both.map((a) => '${a.category} ${a.threshold}'), ['Transport 100', 'Food 80']);
    });

    test('once per threshold per month: a closed 80% comes back only at 100%', () {
      const budgets = {'Food': 100.0};
      expect(budgetAlerts(budgets: budgets, spent: {'Food': 90}, dismissed: {'Food': 80}), isEmpty);
      expect(budgetAlerts(budgets: budgets, spent: {'Food': 120}, dismissed: {'Food': 80}).single.threshold, 100);
      expect(budgetAlerts(budgets: budgets, spent: {'Food': 120}, dismissed: {'Food': 100}), isEmpty);
    });

    test('dismissed map is per month, and the overall budget never alerts here', () {
      final p = {
        'monthlyBudget': 10, // the overall budget is the Ledger ring's, unchanged
        'categoryBudgets': {'Food': 100},
        'budgetAlertsDismissed': {
          '2026-11': {'Food': 100}
        },
      };
      expect(dismissedAlerts(p, DateTime(2026, 12)), isEmpty);
      expect(dismissedAlerts(p, DateTime(2026, 11)), {'Food': 100});
      expect(topBudgetAlert(p, _txns(85), _now)?.category, 'Food', reason: "November's close doesn't count");
      expect(topBudgetAlert({'monthlyBudget': 10}, _txns(85), _now), isNull);
    });
  });

  test('Budgets form: only positive numbers are saved', () {
    final v = BudgetsView.valuesOf(' 1500 ', {'Food': '400', 'Transport': '', 'Shopping': 'abc', 'Others': '0'});
    expect(v.monthly, 1500);
    expect(v.byCategory, {'Food': 400.0});
    expect(BudgetsView.valuesOf('', {}).monthly, 0);
  });

  testWidgets('Budgets screen shows this month per category and saves', (t) async {
    final saved = <(double, Map<String, double>)>[];
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: BudgetsView(
          profile: const {'monthlyBudget': 1000, 'categoryBudgets': {'Food': 100}},
          txns: _txns(85),
          now: _now,
          save: (m, c) async => saved.add((m, c))),
    ));
    expect(find.text('RM 85.00 of RM 100.00 this month'), findsOneWidget);
    expect(find.text('RM 125.00 of RM 1000.00 this month'), findsOneWidget);
    await t.tap(find.text('Save budgets'));
    await t.pump();
    expect(saved.single.$1, 1000);
    expect(saved.single.$2, {'Food': 100.0});
  });

  for (final b in Brightness.values) {
    testWidgets('alert card and Budgets at the largest text, every accent, ${b.name}: no overflow', (t) async {
      for (final accent in kThemeColors.values) {
        await t.pumpWidget(MaterialApp(
          theme: keihiTheme(accent, b),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2.6), disableAnimations: true),
            child: Scaffold(
              body: ListView(children: [
                BudgetAlertCard(
                    alert: const BudgetAlert(category: 'Entertainment', spent: 612.4, limit: 500, threshold: 100),
                    onClose: () {},
                    onOpen: () {}),
              ]),
            ),
          ),
        ));
        expect(t.takeException(), isNull);
        await t.pumpWidget(MaterialApp(
          theme: keihiTheme(accent, b),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2.6)),
            child: BudgetsView(profile: const {}, txns: _txns(85), now: _now, save: (_, _) async {}),
          ),
        ));
        expect(t.takeException(), isNull);
      }
    });
  }
}
