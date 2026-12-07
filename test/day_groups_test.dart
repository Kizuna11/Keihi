// Day grouping: "Today", "Yesterday" and dates, day totals that add up to the list total, and the header widget.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/day_groups.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ledger/transactions_page.dart';
import 'package:keihi/theme/keihi_theme.dart';

Txn _t(String s, DateTime d, double a) => Txn(store: s, amount: a, date: d, category: 'Food', items: const []);

void main() {
  final now = DateTime(2026, 12, 8, 10);

  test('labels: Today, Yesterday, then weekday and date', () {
    expect(dayLabel(DateTime(2026, 12, 8, 23, 59), now), 'Today');
    expect(dayLabel(DateTime(2026, 12, 7), now), 'Yesterday');
    expect(dayLabel(DateTime(2026, 12, 5), now), 'Sat, 5 Dec 2026');
    expect(dayLabel(DateTime(2026, 11, 30), DateTime(2026, 12, 1)), 'Yesterday', reason: 'across a month');
    expect(dayLabel(DateTime(2025, 12, 31), DateTime(2026, 1, 1)), 'Yesterday', reason: 'across a year');
  });

  test('groups by calendar day, newest first, keeping the order inside a day, with day totals', () {
    final list = [
      _t('A', DateTime(2026, 12, 8, 18), 10),
      _t('B', DateTime(2026, 12, 8, 9), 5.5),
      _t('C', DateTime(2026, 12, 7, 12), 20),
      _t('D', DateTime(2026, 12, 1), 1.25),
      _t('E', DateTime(2026, 12, 7, 8), 4),
    ];
    final g = groupByDay(list, now);
    expect(g.map((e) => e.label), ['Today', 'Yesterday', 'Tue, 1 Dec 2026']);
    expect(g[0].txns.map((t) => t.store), ['A', 'B']);
    expect(g[1].txns.map((t) => t.store), ['C', 'E']);
    expect(g.map((e) => e.total), [15.5, 24, 1.25]);
    final sum = g.fold<double>(0, (a, e) => a + e.total);
    expect(sum, list.fold<double>(0, (a, t) => a + t.amount));
    expect(g.expand((e) => e.txns).length, list.length);
  });

  test('an empty list has no groups', () => expect(groupByDay(const [], now), isEmpty));

  testWidgets('the header shows the day and its total and is a heading for screen readers', (t) async {
    final handle = t.ensureSemantics();
    final g = groupByDay([_t('A', now, 12.3), _t('B', now, 1)], now).single;
    await t.pumpWidget(MaterialApp(theme: keihiTheme(KeihiColors.yellow, Brightness.light), home: Scaffold(body: DayHeader(g))));
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('RM 13.30'), findsOneWidget);
    final node = t.getSemantics(find.byType(DayHeader));
    expect(node.label, 'Today, 2 receipts, RM 13.30');
    expect(node.flagsCollection.isHeader, isTrue);
    handle.dispose();
  });
}
