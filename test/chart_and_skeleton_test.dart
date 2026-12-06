// Tests for the Ledger skeleton (shows, then hides), the daily chart's today highlight, and the shared category colours.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/category_style.dart';
import 'package:keihi/widgets/daily_chart.dart';
import 'package:keihi/widgets/skeleton.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

Widget _wrap(Widget w, {bool reduceMotion = false, double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: reduceMotion, textScaler: TextScaler.linear(scale)),
          child: child!),
      home: Scaffold(body: w),
    );

void main() {
  testWidgets('skeleton shows while loading, then gives way to the content', (t) async {
    Widget page(bool loading) => _wrap(SkeletonSwitcher(
        loading: loading, skeleton: const LedgerSkeleton(), builder: (_) => const Text('RM 80.50')));
    await t.pumpWidget(page(true));
    expect(find.byType(LedgerSkeleton), findsOneWidget);
    expect(find.text('RM 80.50'), findsNothing);
    await t.pumpWidget(page(false));
    await t.pump(const Duration(milliseconds: 300)); // the cross-fade
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(LedgerSkeleton), findsNothing);
    expect(find.text('RM 80.50'), findsOneWidget);
  });

  testWidgets('with "reduce animations" on, the skeleton does not pulse', (t) async {
    await t.pumpWidget(_wrap(const LedgerSkeleton(), reduceMotion: true));
    await t.pumpAndSettle(); // would time out if it kept pulsing
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('skeleton at the largest font size: no overflow', (t) async {
    await t.pumpWidget(_wrap(const LedgerSkeleton(), reduceMotion: true, scale: 2));
    expect(t.takeException(), isNull);
  });

  testWidgets('daily chart: today is named, with its amount, for screen readers', (t) async {
    final now = DateTime.now();
    final st = MonthStats([
      Txn(store: 'A', amount: 12.30, date: DateTime(now.year, now.month, now.day), category: 'Food'),
    ], monthOf(now), now);
    final handle = t.ensureSemantics();
    await t.pumpWidget(_wrap(SingleChildScrollView(child: DailyChart(st))));
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Tap a bar to see its amount'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Today, ${now.day} .*: RM 12.30')), findsOneWidget);
    handle.dispose();
  });

  test('category colours: the same colour for a name every time, readable on light and dark', () {
    expect(categoryColor('Groceries'), categoryColor('Groceries'));
    for (final name in ['Food', 'Transport', 'Shopping', 'Entertainment', 'Others', 'Groceries', 'Bills', 'Pets',
        'Health', 'Travel', 'Coffee', 'Gifts', 'Kids', 'Phone', 'Parking']) {
      for (final bg in const [Color(0xFFFDFDFB), Color(0xFFF8F7F3), Color(0xFF1C1B1A), Color(0xFF232221)]) {
        expect(_contrast(categoryColor(name), bg), greaterThanOrEqualTo(3), reason: '$name on $bg');
      }
    }
  });
}
