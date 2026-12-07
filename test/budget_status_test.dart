// Smarter budget ring: status thresholds (60% and 85%), colours per status, the status line and its semantics.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/budget_status.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce), child: Scaffold(body: Center(child: child))),
    );

void main() {
  test('thresholds: below 60% on track, 60 to 85% getting close, above 85% almost, over the budget over', () {
    expect(BudgetStatus.of(0, 500), BudgetStatus.onTrack);
    expect(BudgetStatus.of(299.99, 500), BudgetStatus.onTrack);
    expect(BudgetStatus.of(300, 500), BudgetStatus.close);
    expect(BudgetStatus.of(425, 500), BudgetStatus.close);
    expect(BudgetStatus.of(425.5, 500), BudgetStatus.nearLimit);
    expect(BudgetStatus.of(500, 500), BudgetStatus.nearLimit);
    expect(BudgetStatus.of(500.01, 500), BudgetStatus.over);
    expect(BudgetStatus.of(50, 0), BudgetStatus.onTrack, reason: 'no budget');
  });

  testWidgets('colours: brand, amber, red', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(_app(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    const normal = KeihiColors.ink;
    expect(BudgetStatus.onTrack.color(ctx, normal: normal), normal);
    expect(BudgetStatus.close.color(ctx, normal: normal), ctx.brand.warn);
    expect(BudgetStatus.nearLimit.color(ctx, normal: normal), Theme.of(ctx).colorScheme.error);
    expect(BudgetStatus.over.color(ctx, normal: normal), Theme.of(ctx).colorScheme.error);
  });

  for (final (spent, label) in [(100.0, 'On track'), (350.0, 'Getting close'), (450.0, 'Almost at limit'), (620.0, 'Over budget')]) {
    testWidgets('ring at RM $spent of RM 500 says "$label" and reads it out', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(_app(BudgetRing(
          spent: spent, budget: 500, color: KeihiColors.ink, onHero: KeihiColors.ink), reduce: true));
      expect(find.text(label), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Budget used: ${BudgetRing.percent(spent, 500)}%. $label')), findsOneWidget);
      handle.dispose();
    });
  }

  testWidgets('a new status colour fades in, and is instant with reduce animations', (t) async {
    Widget ring(Color c, {bool reduce = false}) =>
        _app(BudgetRing(spent: 100, budget: 500, color: c, onHero: KeihiColors.ink), reduce: reduce);
    Color shown() => t.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator)).color!;
    await t.pumpWidget(ring(Colors.black));
    await t.pumpAndSettle();
    await t.pumpWidget(ring(Colors.red));
    await t.pump(const Duration(milliseconds: 50));
    expect(shown(), isNot(Colors.red), reason: 'still fading');
    await t.pumpAndSettle();
    expect(shown(), Colors.red);
    await t.pumpWidget(ring(Colors.blue, reduce: true));
    await t.pump();
    expect(shown(), Colors.blue);
  });
}
