// Tests for the tax relief year summary: sums, caps and remaining per relief, old keys kept, read-only, and the PDF.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ledger/year_summary_page.dart';
import 'package:keihi/services/relief_summary.dart';
import 'package:keihi/theme/keihi_theme.dart';

const _rules = ReliefRules(year: 2026, reliefs: [
  Relief('Lifestyle', 2500, 'Books, gadgets, internet'),
  Relief('Sports', 1000, 'Sports equipment'),
  Relief('Medical', 10000, 'Medical'),
]);

final _all = [
  Txn(store: 'MPH', amount: 80, date: DateTime(2026, 3, 2), category: 'Shopping', items: const [
    TxnItem(name: 'Novel', price: 45.9, relief: 'Lifestyle'),
    TxnItem(name: 'Snack', price: 4.1),
  ]),
  Txn(store: 'Decathlon', amount: 1200, date: DateTime(2026, 5, 9), category: 'Shopping', items: const [
    TxnItem(name: 'Racket', price: 850, relief: 'Sports'),
    TxnItem(name: 'Shoes', price: 350, relief: 'Sports'),
  ]),
  Txn(store: 'Old shop', amount: 30, date: DateTime(2026, 6, 1), category: 'Others', items: const [
    TxnItem(name: 'Thing', price: 30, relief: 'Retired key'), // a key no longer in the rules
  ]),
  Txn(store: 'Last year', amount: 99, date: DateTime(2025, 12, 20), category: 'Shopping', items: const [
    TxnItem(name: 'Book', price: 99, relief: 'Lifestyle'),
  ]),
];

void main() {
  test('claimed, cap and remaining per relief; over the cap counts only up to the cap', () {
    final s = ReliefYearSummary.of(_all, _rules, 2026);
    final byKey = {for (final l in s.lines) l.relief.key: l};
    expect(byKey['Lifestyle']!.claimed, closeTo(45.9, 0.001));
    expect(byKey['Lifestyle']!.remaining, closeTo(2454.1, 0.001));
    expect(byKey['Sports']!.claimed, 1200);
    expect(byKey['Sports']!.remaining, 0);
    expect(byKey['Sports']!.counted, 1000);
    expect(byKey['Medical']!.items, isEmpty, reason: 'every relief is listed, tagged or not');
    expect(byKey['Retired key']!.claimed, 30, reason: 'a tag whose key left the rules is not lost');
    expect(s.claimed, closeTo(1275.9, 0.001));
    expect(s.counted, closeTo(1075.9, 0.001));
    expect(s.itemCount, 4);
  });

  test('other years are left out, and the receipts behind a relief are newest first', () {
    final s = ReliefYearSummary.of(_all, _rules, 2025);
    expect(s.claimed, 99);
    final sports = ReliefYearSummary.of(_all, _rules, 2026).lines.firstWhere((l) => l.relief.key == 'Sports');
    expect(sports.items.map((p) => p.$2.name), ['Racket', 'Shoes']);
  });

  test('read-only: the transactions and their tags are not changed', () {
    final before = [for (final t in _all) t.toMap().toString()];
    ReliefYearSummary.of(_all, _rules, 2026);
    expect([for (final t in _all) t.toMap().toString()], before);
  });

  test('years: the current one and every year with a receipt, newest first', () {
    expect(ReliefYearSummary.yearsOf(_all, 2027), [2027, 2026, 2025]);
  });

  test('the PDF is a PDF', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await reliefSummaryPdf(ReliefYearSummary.of(_all, _rules, 2026), source: 'LHDN YA 2026');
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  for (final b in Brightness.values) {
    testWidgets('summary screen, note shown, largest text, every accent, ${b.name}: no overflow', (t) async {
      for (final accent in kThemeColors.values) {
        await t.pumpWidget(MaterialApp(
          theme: keihiTheme(accent, b),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2.6)),
            child: YearSummaryView(
                summary: ReliefYearSummary.of(_all, _rules, 2026), years: const [2026, 2025], onYear: (_) {}, onExport: () {}),
          ),
        ));
        await t.scrollUntilVisible(find.text(kReliefGuideNote), 200, scrollable: find.byType(Scrollable).first);
        expect(t.takeException(), isNull);
      }
      expect(find.text('Export PDF'), findsOneWidget);
    });
  }
}
