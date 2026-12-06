// Widget tests for the Mascot: every expression builds, faces blend, it is decorative, and "reduce animations" keeps it still.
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

  testWidgets('blinks every 4 seconds when animations are on, and is still in between', (t) async {
    await t.pumpWidget(_wrap(const Mascot(blink: true)));
    expect(t.hasRunningAnimations, isFalse, reason: 'nothing redraws between blinks');
    await t.pump(const Duration(seconds: 4));
    expect(t.hasRunningAnimations, isTrue, reason: 'blinking');
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.hasRunningAnimations, isFalse, reason: 'a blink is over in 160 ms');
    await t.pumpWidget(_wrap(const SizedBox())); // dispose cleanly, timer cancelled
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

  MascotPose shown(WidgetTester t) => (t
          .widget<CustomPaint>(find.descendant(of: find.byType(Mascot), matching: find.byType(CustomPaint)))
          .painter! as MascotPainter)
      .pose;

  testWidgets('changing expression blends from one face to the next', (t) async {
    await t.pumpWidget(_wrap(const Mascot(expression: MascotExpression.wink)));
    await t.pumpWidget(_wrap(const Mascot(expression: MascotExpression.happy)));
    await t.pump(const Duration(milliseconds: 60));
    final mid = shown(t);
    expect(mid.wink, inExclusiveRange(0, 1));
    expect(mid.mouth, inExclusiveRange(0, 1));
    await t.pumpAndSettle();
    expect(shown(t).wink, 0);
    expect(shown(t).mouth, 1);
  });

  testWidgets('with "reduce animations" on, a new expression shows at once and nothing moves', (t) async {
    await t.pumpWidget(_wrap(const Mascot(expression: MascotExpression.wink), reduceMotion: true));
    await t.pumpWidget(_wrap(const Mascot(expression: MascotExpression.hiding), reduceMotion: true));
    expect(t.hasRunningAnimations, isFalse);
    expect(shown(t).left, 0);
    for (final e in [MascotExpression.idle, MascotExpression.reading]) {
      await t.pumpWidget(_wrap(Mascot(expression: e), reduceMotion: true));
      await t.pumpAndSettle(); // would time out if the blink or the reading sweep ran
      expect(t.hasRunningAnimations, isFalse);
    }
  });

  testWidgets('idle blinks and reading sweeps the eyes when animations are on', (t) async {
    await t.pumpWidget(_wrap(const Mascot(expression: MascotExpression.reading)));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.hasRunningAnimations, isTrue, reason: 'reading');
    await t.pumpWidget(_wrap(const Mascot(expression: MascotExpression.idle)));
    await t.pump(const Duration(seconds: 4));
    expect(t.hasRunningAnimations, isTrue, reason: 'idle blinks');
    await t.pumpWidget(_wrap(const SizedBox()));
  });

  test('poses: the hiding face has its eyes shut, the wink face matches the icon', () {
    expect(MascotPose.of(MascotExpression.hiding).left, 0);
    expect(MascotPose.of(MascotExpression.hiding).right, 0);
    expect(MascotPose.of(MascotExpression.wink).wink, 1);
    final half = MascotPose.lerp(MascotPose.of(MascotExpression.idle), MascotPose.of(MascotExpression.hiding), 0.5);
    expect(half.left, 0.5);
  });
}
