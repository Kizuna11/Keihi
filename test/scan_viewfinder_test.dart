// Scan viewfinder: brackets in the corners, the scanning line only while reading, the check when done, and stillness with reduce animations.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/scan_viewfinder.dart';

Widget _app({required bool scanning, bool done = false, bool reduce = false}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Scaffold(
          body: ScanViewfinder(
              scanning: scanning, done: done, child: const SizedBox(width: 300, height: 280, child: ColoredBox(color: Colors.grey))),
        ),
      ),
    );

ViewfinderPainter _painter(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((c) => c.painter)
    .whereType<ViewfinderPainter>()
    .single;

double _checkScale(WidgetTester t) => t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

void main() {
  test('brackets sit in the four corners, inset from the edges', () {
    final b = ViewfinderPainter.brackets(const Size(300, 200), 16, 1);
    expect(b.map((p) => p[1]), [const Offset(16, 16), const Offset(284, 16), const Offset(284, 184), const Offset(16, 184)]);
    expect((b[0][0] - b[0][1]).distance, ViewfinderPainter.arm);
    expect((ViewfinderPainter.brackets(const Size(300, 200), 16, 0.5)[0][2] - const Offset(16, 16)).distance,
        ViewfinderPainter.arm / 2);
  });

  testWidgets('while scanning the line sweeps; when done it stops and the check shows', (t) async {
    await t.pumpWidget(_app(scanning: true));
    await t.pump(const Duration(milliseconds: 400));
    final first = _painter(t).line;
    expect(first, isNotNull);
    await t.pump(const Duration(milliseconds: 400));
    expect(_painter(t).line, isNot(first), reason: 'the line moves');
    expect(_checkScale(t), 0);
    await t.pumpWidget(_app(scanning: false, done: true));
    await t.pumpAndSettle();
    expect(_painter(t).line, isNull);
    expect(_checkScale(t), 1);
  });

  testWidgets('reduce animations: brackets at once, no line, nothing running', (t) async {
    await t.pumpWidget(_app(scanning: true, reduce: true));
    await t.pump();
    expect(_painter(t).drawn, 1);
    expect(_painter(t).line, isNull);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('decoration only: nothing extra for screen readers', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app(scanning: false, done: true, reduce: true));
    expect(find.bySemanticsLabel(RegExp('.')), findsNothing);
    handle.dispose();
  });
}
