// Collapsing header and swipe actions: the compact bar's contents and visibility, Edit and Delete behind a row, and the TalkBack actions.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/compact_total_bar.dart';
import 'package:keihi/widgets/transaction_tile.dart';

Widget _app(Widget child, {Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), disableAnimations: true, textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: child),
      ),
    );

void main() {
  final now = DateTime.now();
  final st = MonthStats([Txn(store: 'A', amount: 310, date: now, category: 'Food')], monthOf(now), now);

  testWidgets('compact bar: the total and a small ring, read out with the budget status when shown', (t) async {
    final handle = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(_app(CompactTotalBar(st: st, budget: 500, visible: true, onTap: () => taps++)));
    expect(find.text('RM 310.00'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'This month: RM 310\.00 spent\. Budget used: 62%\. Getting close')), findsOneWidget);
    await t.tap(find.byType(CompactTotalBar));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('compact bar: hidden means not tappable and not read', (t) async {
    final handle = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(_app(CompactTotalBar(st: st, budget: 0, visible: false, onTap: () => taps++)));
    await t.tap(find.byType(CompactTotalBar), warnIfMissed: false);
    expect(taps, 0);
    expect(find.bySemanticsLabel(RegExp('spent')), findsNothing);
    handle.dispose();
  });

  for (final b in Brightness.values) {
    testWidgets('compact bar at the largest text, ${b.name}: no overflow, at least 48 dp', (t) async {
      await t.pumpWidget(_app(CompactTotalBar(st: st, budget: 500, visible: true, onTap: () {}), b: b, scale: 2));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(InkWell)).height, greaterThanOrEqualTo(48));
    });
  }

  final txn = Txn(id: 'x1', store: 'MYDIN', amount: 12.5, date: now, category: 'Food');

  testWidgets('a row offers Edit and Delete to screen readers', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app(ListView(children: [TransactionTile(txn)])));
    final data = t.getSemantics(find.byType(TransactionTile)).getSemanticsData();
    final labels = [
      for (final id in data.customSemanticsActionIds ?? const <int>[]) CustomSemanticsAction.getAction(id)!.label
    ];
    expect(labels, containsAll(['Edit', 'Delete']));
    handle.dispose();
  });

  testWidgets('swiping right shows Edit, swiping left shows Delete', (t) async {
    await t.pumpWidget(_app(ListView(children: [TransactionTile(txn)])));
    final g = await t.startGesture(t.getCenter(find.byType(ListTile)));
    // A few small moves: the first only gets past the touch slop.
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(20, 0));
      await t.pump();
    }
    expect(find.text('Edit'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      await g.moveBy(const Offset(-20, 0));
      await t.pump();
    }
    expect(find.text('Delete'), findsOneWidget);
    await g.moveBy(const Offset(60, 0)); // back to the middle and let go: nothing happens
    await g.up();
    await t.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
  });
}
