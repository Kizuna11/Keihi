// Widget tests for the Tax relief page header (which rules are in use) and the list of reliefs it shows.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/screens/ledger/relief_page.dart';

Widget _wrap(Widget w) => MaterialApp(home: Scaffold(body: w));

void main() {
  testWidgets('shows the Firestore document year and update date', (t) async {
    final rules = ReliefRules(year: 2026, reliefs: kReliefs, updatedAt: DateTime(2026, 11, 1), source: 'LHDN YA 2026');
    await t.pumpWidget(_wrap(ReliefRulesInfo(rules: rules, year: 2026)));
    expect(find.text('Based on LHDN YA 2026, last updated 1 Nov 2026.'), findsOneWidget);
    expect(find.textContaining('Guide only. Please confirm with LHDN before filing.'), findsOneWidget);
  });

  testWidgets('says when the built-in defaults are used', (t) async {
    await t.pumpWidget(_wrap(const ReliefRulesInfo(rules: ReliefRules.defaults, year: 2026)));
    expect(find.text('Based on the built-in defaults (LHDN YA 2026).'), findsOneWidget);
  });

  testWidgets('warns that limits may differ for another year', (t) async {
    await t.pumpWidget(_wrap(const ReliefRulesInfo(rules: ReliefRules.defaults, year: 2025)));
    expect(find.textContaining('Limits may differ for 2025.'), findsOneWidget);
  });

  test('reliefs tagged on items but missing from the loaded list are still shown', () {
    const loaded = [Relief('Sports', 1000, '')];
    final shown = reliefsToShow(loaded, ['Sports', 'Lifestyle', 'Not a relief']);
    expect(shown.map((r) => r.key), ['Sports', 'Lifestyle']);
  });
}
