// Trend on the total: same-days comparison with last month, hidden without last month's data; daily totals and the sparkline.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/month_trend.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/trend_chip.dart';

Txn _t(DateTime d, double a) => Txn(store: 'S', amount: a, date: d, category: 'Food', items: const []);

void main() {
  final now = DateTime(2026, 12, 10, 15);
  final dec = DateTime(2026, 12);

  test('hidden when last month has no receipts', () {
    expect(MonthTrend.of([_t(DateTime(2026, 12, 2), 50)], dec, now), isNull);
    expect(MonthTrend.of(const [], dec, now), isNull);
  });

  test('hidden when last month had receipts only after the same days', () {
    expect(MonthTrend.of([_t(DateTime(2026, 12, 2), 50), _t(DateTime(2026, 11, 25), 80)], dec, now), isNull);
  });

  test('compares only the same number of days of last month', () {
    final all = [
      _t(DateTime(2026, 12, 3), 60),
      _t(DateTime(2026, 12, 9), 28),
      _t(DateTime(2026, 11, 5), 100), // inside the first 10 days
      _t(DateTime(2026, 11, 20), 500), // after day 10: not compared
    ];
    final tr = MonthTrend.of(all, dec, now)!;
    expect(tr.days, 10);
    expect(tr.current, 88);
    expect(tr.previous, 100);
    expect(tr.percent, -12);
    expect(tr.down, isTrue);
    expect(tr.label, 'down 12% vs last month');
  });

  test('up and same', () {
    expect(MonthTrend.of([_t(DateTime(2026, 12, 1), 150), _t(DateTime(2026, 11, 1), 100)], dec, now)!.label,
        'up 50% vs last month');
    final same = MonthTrend.of([_t(DateTime(2026, 12, 1), 100), _t(DateTime(2026, 11, 1), 100)], dec, now)!;
    expect(same.same, isTrue);
    expect(same.label, 'same as last month');
  });

  test('a past month compares its whole length; a shorter previous month simply ends earlier', () {
    final all = [_t(DateTime(2026, 3, 31), 40), _t(DateTime(2026, 2, 28), 80)];
    final tr = MonthTrend.of(all, DateTime(2026, 3), now)!;
    expect(tr.days, 31);
    expect(tr.previous, 80);
    expect(tr.percent, -50);
  });

  test('January compares with December of the year before', () {
    final tr = MonthTrend.of([_t(DateTime(2027, 1, 2), 10), _t(DateTime(2026, 12, 1), 20)], DateTime(2027, 1),
        DateTime(2027, 1, 5))!;
    expect(tr.previous, 20);
  });

  test('daily totals: 14 days ending on the given day, across a month boundary', () {
    final d = dailyTotals([
      _t(DateTime(2026, 12, 10, 9), 5),
      _t(DateTime(2026, 12, 10, 20), 7),
      _t(DateTime(2026, 11, 27), 3), // first of the 14 days
      _t(DateTime(2026, 11, 26), 99), // too early
      _t(DateTime(2026, 12, 11), 99), // after the end
    ], now);
    expect(d.length, 14);
    expect(d.first, 3);
    expect(d.last, 12);
    expect(d.fold<double>(0, (a, v) => a + v), 15);
  });

  test('sparkline points: evenly spaced, the highest at the top, zero at the bottom', () {
    final p = SparklinePainter.points([0, 5, 10], const Size(100, 24));
    expect(p.map((o) => o.dx), [0, 50, 100]);
    expect(p[2].dy, 2);
    expect(p[0].dy, 22);
    expect(SparklinePainter.points(const [], const Size(10, 10)), isEmpty);
  });

  testWidgets('the chip reads the change out and colours only a drop', (t) async {
    final handle = t.ensureSemantics();
    const down = MonthTrend(current: 88, previous: 100, days: 10);
    const up = MonthTrend(current: 120, previous: 100, days: 10);
    await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: const Scaffold(body: Column(children: [TrendChip(down), TrendChip(up)]))));
    expect(find.text('down 12% vs last month'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Spending down 12% compared with the first 10 days')), findsOneWidget);
    final icons = t.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons[0].color, KeihiColors.goodLight);
    expect(icons[1].color, KeihiColors.ink);
    handle.dispose();
  });
}
