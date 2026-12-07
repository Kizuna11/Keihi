// Chart restyle: text summaries under the daily chart and the donut, no data and a lot of data, in light, dark and the largest text.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/category_card.dart';
import 'package:keihi/widgets/daily_chart.dart';

Txn _t(DateTime d, double a, [String c = 'Food']) => Txn(store: 'S', amount: a, date: d, category: c);

Widget _app(Widget child, {Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

void main() {
  final now = DateTime(2026, 12, 10);
  final dec = DateTime(2026, 12);

  test('daily summary: highest day, average and days with spending; none when empty', () {
    final st = MonthStats([_t(DateTime(2026, 12, 3), 40), _t(DateTime(2026, 12, 9), 10)], dec, now);
    expect(dailySummary(st, now), 'Highest: 3 Dec, RM 40.00. Average RM 5.00 a day. Spent on 2 of 10 days so far.');
    expect(dailySummary(MonthStats(const [], dec, now), now), 'No spending in December 2026 yet.');
    final past = MonthStats([_t(DateTime(2026, 11, 3), 30)], DateTime(2026, 11), now);
    expect(dailySummary(past, now), 'Highest: 3 Nov, RM 30.00. Average RM 1.00 a day. Spent on 1 of 30 days.');
  });

  test('category summary: biggest share first, then the next two', () {
    final st = MonthStats([
      _t(DateTime(2026, 12, 1), 50),
      _t(DateTime(2026, 12, 1), 30, 'Transport'),
      _t(DateTime(2026, 12, 1), 15, 'Shopping'),
      _t(DateTime(2026, 12, 1), 5, 'Others'),
    ], dec, now);
    expect(categorySummary(st), 'Food is the biggest: 50% (RM 50.00). Then Transport 30%, Shopping 15%. 4 categories in all.');
    expect(categorySummary(MonthStats([_t(DateTime(2026, 12, 1), 5)], dec, now)),
        'Food is the biggest: 100% (RM 5.00). 1 category in all.');
    expect(categorySummary(MonthStats(const [], dec, now)), 'No spending by category yet.');
  });

  testWidgets('no data: summaries only, no chart', (t) async {
    final st = MonthStats(const [], dec, now);
    await t.pumpWidget(_app(Column(children: [DailyChart(st), CategoryCard(st)])));
    expect(find.byType(BarChart), findsNothing);
    expect(find.byType(PieChart), findsNothing);
    expect(find.text('No spending by category yet.'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('lots of data, ${b.name}, text x$scale: builds without overflow, rounded gradient bars', (t) async {
        final st = MonthStats([
          for (var d = 1; d <= 31; d++)
            _t(DateTime(2026, 10, d), d * 13.7, ['Food', 'Transport', 'Shopping', 'Entertainment', 'Others', 'Pets',
                'Bills', 'Kids', 'Travel', 'Health'][d % 10]),
        ], DateTime(2026, 10), now);
        await t.pumpWidget(_app(Column(children: [DailyChart(st), CategoryCard(st)]), b: b, scale: scale));
        expect(t.takeException(), isNull);
        final rod = t.widget<BarChart>(find.byType(BarChart)).data.barGroups.first.barRods.single;
        expect(rod.gradient, isNotNull);
        expect(rod.borderRadius, BorderRadius.vertical(top: Radius.circular(rod.width / 2)));
        expect(find.textContaining('Highest: 31 Oct'), findsOneWidget);
      });
    }
  }
}
