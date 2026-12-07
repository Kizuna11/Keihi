// Keihi recap: the page data (from Dart only), the home window, the months offered, and the story's taps, pause, auto-advance and reduce animations.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/recap.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/recap/recap_page.dart';
import 'package:keihi/theme/keihi_theme.dart';

Txn _t(DateTime d, double a, {String store = 'MYDIN', String cat = 'Food', List<TxnItem> items = const []}) =>
    Txn(store: store, amount: a, date: d, category: cat, items: items);

final _nov = DateTime(2026, 11);
final _now = DateTime(2026, 12, 3);
final _all = [
  _t(DateTime(2026, 11, 2), 40, store: 'MYDIN'),
  _t(DateTime(2026, 11, 2), 20, store: 'Mydin'),
  _t(DateTime(2026, 11, 9), 5.5, store: 'Kedai Aman', cat: 'Transport'),
  _t(DateTime(2026, 11, 20), 30, store: 'MPH', cat: 'Shopping', items: const [
    TxnItem(name: 'Novel', price: 30, relief: 'Lifestyle'),
  ]),
  _t(DateTime(2026, 10, 5), 100), // the month before, for the trend
];

void main() {
  test('page data: total, trend, top category, busiest and lightest day, top store, relief, budget', () {
    final d = RecapData.of(_all, _nov, _now, budget: 120)!;
    expect(d.count, 4);
    expect(d.total, 95.5);
    expect(d.trend!.label, 'down 5% vs last month');
    expect(d.topCategory!.category, 'Food');
    expect(d.topCategory!.percent, 63);
    expect(d.busiestDay, (day: 2, amount: 60.0));
    expect(d.cheapestDay, (day: 9, amount: 5.5));
    expect(d.topStore!.visits, 2, reason: 'MYDIN and Mydin are one store');
    expect(d.topStore!.amount, 60);
    expect(d.reliefItems, 1);
    expect(d.reliefTotal, 30);
    expect(d.underBudget, isTrue);
    expect(d.budgetLine, 'RM 24.50 under your RM 120.00 budget');
    expect(RecapData.of(_all, _nov, _now, budget: 50)!.budgetLine, 'RM 45.50 over your RM 50.00 budget');
    expect(RecapData.of(_all, _nov, _now)!.budgetLine, '');
  });

  test('never for a month with no data; one day of spending has no separate lightest day', () {
    expect(RecapData.of(_all, DateTime(2026, 9), _now), isNull);
    final one = RecapData.of([_t(DateTime(2026, 9, 3), 10)], DateTime(2026, 9), _now)!;
    expect(one.cheapestDay, isNull);
    expect(one.trend, isNull);
    expect(one.reliefItems, 0);
  });

  test('home window: the last 3 days of a month and the first 7 of the next', () {
    expect(recapWindowMonth(DateTime(2026, 11, 27)), isNull);
    expect(recapWindowMonth(DateTime(2026, 11, 28)), DateTime(2026, 11));
    expect(recapWindowMonth(DateTime(2026, 11, 30)), DateTime(2026, 11));
    expect(recapWindowMonth(DateTime(2026, 12, 1)), DateTime(2026, 11));
    expect(recapWindowMonth(DateTime(2026, 12, 7)), DateTime(2026, 11));
    expect(recapWindowMonth(DateTime(2026, 12, 8)), isNull);
    expect(recapWindowMonth(DateTime(2027, 2, 26)), DateTime(2027, 2), reason: 'February has 28 days');
    expect(recapWindowMonth(DateTime(2027, 1, 3)), DateTime(2026, 12), reason: 'across a year');
  });

  test('home card needs 3 receipts in the window month', () {
    expect(homeRecapMonth(_all, _now), _nov);
    expect(homeRecapMonth(_all.take(2).toList(), _now), isNull);
    expect(homeRecapMonth(_all, DateTime(2026, 12, 15)), isNull);
  });

  test('Profile list: past months with at least 3 receipts, newest first', () {
    final all = [..._all, for (var i = 1; i <= 3; i++) _t(DateTime(2026, 8, i), 1), for (var i = 1; i <= 5; i++) _t(DateTime(2026, 12, i), 1)];
    expect(recapMonths(all, _now), [_nov, DateTime(2026, 8)], reason: 'not this month, not October (1 receipt)');
    expect(recapMonths(const [], _now), isEmpty);
  });

  // The MediaQuery goes in the app's builder so the pushed recap route sees it too.
  Widget app(RecapData d, {bool reduce = false, Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, b),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(
              size: const Size(360, 780), disableAnimations: reduce, textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
            builder: (c) => Scaffold(
                body: Center(
                    child: TextButton(
                        onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => RecapPage(data: d))),
                        child: const Text('open'))))),
      );

  for (final b in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('every page builds, ${b.name}, text x$scale', (t) async {
        await t.pumpWidget(app(RecapData.of(_all, _nov, _now, budget: 50)!, reduce: true, b: b, scale: scale));
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        for (var i = 0; i < RecapPageKind.values.length; i++) {
          expect(t.takeException(), isNull, reason: 'page $i');
          if (i < RecapPageKind.values.length - 1) {
            await t.tap(find.byTooltip('Next page'));
            await t.pump();
          }
        }
        expect(find.text('Next month is a fresh start'), findsOneWidget, reason: 'over budget: supportive');
        await t.tap(find.text('Done'));
        await t.pumpAndSettle();
        expect(find.byType(RecapPage), findsNothing);
      });
    }
  }

  testWidgets('tap right goes on, tap left goes back; it moves on by itself after 5 s; holding pauses', (t) async {
    await t.pumpWidget(app(RecapData.of(_all, _nov, _now)!));
    await t.tap(find.text('open'));
    await t.pump(); // the push
    await t.pump(const Duration(milliseconds: 400)); // the route is in, well before 5 s
    expect(find.text('Your November 2026'), findsOneWidget);
    await t.tapAt(const Offset(300, 400));
    await t.pump(const Duration(milliseconds: 400)); // past the page change, well before 5 s
    expect(find.text('You spent'), findsOneWidget);
    await t.tapAt(const Offset(40, 400));
    await t.pump(const Duration(milliseconds: 400)); // past the page change, well before 5 s
    expect(find.text('Your November 2026'), findsOneWidget);
    await t.pump(RecapPage.pageTime + const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400)); // past the page change, well before 5 s
    expect(find.text('You spent'), findsOneWidget, reason: 'auto-advance');
    final g = await t.startGesture(const Offset(200, 400));
    await t.pump(const Duration(milliseconds: 600)); // long press: paused
    await t.pump(RecapPage.pageTime);
    expect(find.text('You spent'), findsOneWidget, reason: 'paused while held');
    await g.up();
    await t.pump(); // the timer starts again from this frame
    await t.pump(RecapPage.pageTime + const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400)); // past the page change, well before 5 s
    expect(find.text('Top category'), findsOneWidget);
  });

  testWidgets('reduce animations: no auto-advance and nothing keeps running', (t) async {
    await t.pumpWidget(app(RecapData.of(_all, _nov, _now)!, reduce: true));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.pump(RecapPage.pageTime * 2);
    expect(find.text('Your November 2026'), findsOneWidget);
    expect(t.hasRunningAnimations, isFalse);
    expect(find.byTooltip('Close recap'), findsOneWidget);
  });
}
