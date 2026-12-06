// Widget tests for the Mascot: every expression builds at 48 and 160 px, it is decorative, and blinking obeys "reduce animations".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/widgets/mascot.dart';

Widget _wrap(Widget w, {bool reduceMotion = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: Center(child: w)),
      ),
    );

void main() {
  for (final e in MascotExpression.values) {
    for (final size in [48.0, 160.0]) {
      testWidgets('${e.name} builds at $size px', (t) async {
        await t.pumpWidget(_wrap(Mascot(size: size, expression: e)));
        expect(t.takeException(), isNull);
        expect(t.getSize(find.byType(Mascot)), Size.square(size));
      });
    }
  }

  testWidgets('decorative: screen readers skip it', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_wrap(const Column(mainAxisSize: MainAxisSize.min, children: [
      Mascot(expression: MascotExpression.happy),
      Text('Saved'),
    ])));
    expect(find.descendant(of: find.byType(Mascot), matching: find.byType(ExcludeSemantics)), findsOneWidget);
    expect(find.bySemanticsLabel('Saved'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('blink runs when animations are on', (t) async {
    await t.pumpWidget(_wrap(const Mascot(blink: true)));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpWidget(_wrap(const SizedBox())); // dispose cleanly
  });

  testWidgets('no blink with "reduce animations" on, so nothing keeps animating', (t) async {
    await t.pumpWidget(_wrap(const Mascot(blink: true), reduceMotion: true));
    await t.pumpAndSettle(); // would time out if the blink kept running
    expect(t.hasRunningAnimations, isFalse);
  });

  test('blink timing: open most of the time, shut briefly at the end of the cycle', () {
    expect(MascotPainter.openness(0), 1);
    expect(MascotPainter.openness(0.5), 1);
    expect(MascotPainter.openness(0.98), closeTo(0.1, 0.001));
    expect(MascotPainter.openness(1), closeTo(1, 0.001));
  });
}
