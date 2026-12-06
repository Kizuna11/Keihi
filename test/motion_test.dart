// Tests for the motion helpers: staggered entrance (first 8 only, once), press-scale, fade between states, reduced motion.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/widgets/motion.dart';

Widget _wrap(Widget w, {bool reduceMotion = false}) => MaterialApp(
      home: MediaQuery(
          data: MediaQueryData(size: const Size(400, 800), disableAnimations: reduceMotion), child: Scaffold(body: w)),
    );

Widget _list({Key? key}) => StaggerScope(
    key: key,
    child: ListView(children: [
      for (var i = 0; i < 12; i++) Stagger(index: i, child: SizedBox(height: 40, child: Text('row $i'))),
    ]));

double _opacity(WidgetTester t, String text) {
  final fade = find.ancestor(of: find.text(text), matching: find.byType(FadeTransition));
  return fade.evaluate().isEmpty ? 1 : t.widget<FadeTransition>(fade.first).opacity.value;
}

void main() {
  testWidgets('the first rows come in one after another; row 9 onwards shows at once', (t) async {
    await t.pumpWidget(_wrap(_list()));
    await t.pump(const Duration(milliseconds: 100));
    expect(_opacity(t, 'row 0'), greaterThan(_opacity(t, 'row 3')));
    expect(_opacity(t, 'row 7'), 0);
    expect(_opacity(t, 'row 8'), 1);
    await t.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      expect(_opacity(t, 'row $i'), 1);
    }
  });

  testWidgets('only once: rows built again later just show', (t) async {
    await t.pumpWidget(_wrap(_list()));
    await t.pumpAndSettle();
    await t.pumpWidget(_wrap(_list())); // e.g. a new receipt arrives
    expect(t.hasRunningAnimations, isFalse);
    expect(_opacity(t, 'row 0'), 1);
  });

  testWidgets('a new key (another month) plays it again', (t) async {
    await t.pumpWidget(_wrap(_list(key: const ValueKey(1))));
    await t.pumpAndSettle();
    await t.pumpWidget(_wrap(_list(key: const ValueKey(2))));
    await t.pump(const Duration(milliseconds: 50));
    expect(_opacity(t, 'row 0'), lessThan(1));
    await t.pumpAndSettle();
  });

  testWidgets('with "reduce animations" on, everything shows at once', (t) async {
    await t.pumpWidget(_wrap(_list(), reduceMotion: true));
    expect(t.hasRunningAnimations, isFalse);
    expect(_opacity(t, 'row 0'), 1);
    expect(_opacity(t, 'row 7'), 1);
  });

  group('press-scale', () {
    double scale(WidgetTester t) => t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    testWidgets('shrinks while pressed, comes back on release, and the tap still goes through', (t) async {
      var taps = 0;
      await t.pumpWidget(_wrap(Center(child: PressScale(child: FilledButton(onPressed: () => taps++, child: const Text('Save'))))));
      final g = await t.startGesture(t.getCenter(find.text('Save')));
      await t.pump();
      expect(scale(t), lessThan(1));
      await g.up();
      await t.pumpAndSettle();
      expect(scale(t), 1);
      expect(taps, 1);
    });

    testWidgets('lets go when the finger starts scrolling', (t) async {
      await t.pumpWidget(_wrap(Center(child: PressScale(child: FilledButton(onPressed: () {}, child: const Text('Save'))))));
      final g = await t.startGesture(t.getCenter(find.text('Save')));
      await t.pump();
      await g.moveBy(const Offset(0, 40));
      await t.pump();
      expect(scale(t), 1);
      await g.up();
    });

    testWidgets('with "reduce animations" on it stays still', (t) async {
      await t.pumpWidget(_wrap(Center(child: PressScale(child: FilledButton(onPressed: () {}, child: const Text('Save')))),
          reduceMotion: true));
      final g = await t.startGesture(t.getCenter(find.text('Save')));
      await t.pump();
      expect(scale(t), 1);
      await g.up();
    });
  });

  testWidgets('fade switcher: fades between states; instant with "reduce animations" on', (t) async {
    Widget state(String s, {bool reduce = false}) =>
        _wrap(FadeSwitcher(child: Text(s, key: ValueKey(s))), reduceMotion: reduce);
    await t.pumpWidget(state('Loading'));
    await t.pumpWidget(state('Loaded'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Loading'), findsOneWidget, reason: 'still fading out');
    await t.pumpAndSettle();
    expect(find.text('Loading'), findsNothing);

    await t.pumpWidget(state('Empty', reduce: true));
    await t.pumpWidget(state('List', reduce: true));
    await t.pump();
    expect(find.text('Empty'), findsNothing);
    expect(find.text('List'), findsOneWidget);
  });
}
