// Tests for the save coin: it flies from Save to the month total within 900 ms, is decorative, and respects reduced motion.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/widgets/coin_pop.dart';

/// A page with a month total near the top and a Save button near the bottom; Save launches the coin.
Widget _page({bool reduceMotion = false, bool totalVisible = true}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(400, 800), disableAnimations: reduceMotion),
        child: Scaffold(
          body: Column(children: [
            const SizedBox(height: 80),
            TickerMode(
                enabled: totalVisible,
                child: const CoinTarget(slot: CoinSlot.total, child: SizedBox(width: 120, height: 40))),
            const Spacer(),
            const CoinTarget(slot: CoinSlot.nav, child: SizedBox(width: 60, height: 40)),
            Builder(
                builder: (c) => CoinTarget(
                    slot: CoinSlot.source,
                    child: FilledButton(onPressed: () => CoinPop.launch(c), child: const Text('Save')))),
            const SizedBox(height: 40),
          ]),
        ),
      ),
    );

Offset _coinAt(WidgetTester t) => t.getCenter(find.byType(Coin));

/// Frame by frame to the end of the flight and the mascot's happy moment.
Future<void> _finish(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(() => CoinPop.celebrating.value = false);

  testWidgets('pops up from Save, flies to the month total and drops in, all within 900 ms', (t) async {
    await t.pumpWidget(_page());
    final save = t.getCenter(find.text('Save'));
    final total = CoinTarget.rectOf(CoinSlot.total)!.center;
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.byType(Coin), findsOneWidget);
    await t.pump(const Duration(milliseconds: 190));
    expect(_coinAt(t).dy, lessThan(save.dy), reason: 'popped up above the button');
    await t.pump(const Duration(milliseconds: 500)); // about 0.77 of the way
    expect((_coinAt(t) - total).distance, lessThan(40), reason: 'arrived at the month total');
    expect(CoinPop.celebrating.value, isFalse);
    await t.pump(const Duration(milliseconds: 20));
    expect(CoinPop.celebrating.value, isTrue, reason: 'the mascot is happy as it lands');
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byType(Coin), findsNothing, reason: 'gone after 900 ms');
    await t.pump(const Duration(milliseconds: 1300));
    expect(CoinPop.celebrating.value, isFalse);
  });

  testWidgets('if the month total is on a hidden tab, it lands on the Ledger tab', (t) async {
    await t.pumpWidget(_page(totalVisible: false));
    expect(CoinTarget.rectOf(CoinSlot.total), isNull);
    final nav = CoinTarget.rectOf(CoinSlot.nav)!.center;
    await t.tap(find.text('Save'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 695));
    expect((_coinAt(t) - nav).distance, lessThan(40));
    await _finish(t);
  });

  testWidgets('decorative: ignores touches and screen readers skip it', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_page());
    await t.tap(find.text('Save'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.ancestor(of: find.byType(Coin), matching: find.byType(IgnorePointer)), findsWidgets);
    expect(find.ancestor(of: find.byType(Coin), matching: find.byType(ExcludeSemantics)), findsWidgets);
    await _finish(t);
    handle.dispose();
  });

  testWidgets('with "reduce animations" on: no coin, the mascot is still happy for a moment', (t) async {
    await t.pumpWidget(_page(reduceMotion: true));
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.byType(Coin), findsNothing);
    expect(CoinPop.celebrating.value, isTrue);
    await t.pump(const Duration(milliseconds: 1300));
    expect(CoinPop.celebrating.value, isFalse);
  });
}
