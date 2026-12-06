// Widget tests for the Scan tab's large round scan button: one labelled button, a halo that obeys reduced motion, large fonts.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/scan/scan_page.dart';
import 'package:keihi/theme/keihi_theme.dart';

Widget _wrap(VoidCallback onTap, {double scale = 1, bool reduceMotion = false, Brightness b = Brightness.light}) =>
    MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(
            size: const Size(360, 800), textScaler: TextScaler.linear(scale), disableAnimations: reduceMotion),
        child: Scaffold(
            body: SingleChildScrollView(
                child: BigScanButton(
                    title: 'Scan receipt',
                    subtitle: 'Finds the edges, crops and straightens the receipt for you',
                    onTap: onTap))),
      ),
    );

void main() {
  testWidgets('one button for screen readers, with the same title and subtitle; a tap scans', (t) async {
    final handle = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(_wrap(() => taps++));
    expect(find.bySemanticsLabel('Scan receipt'), findsOneWidget);
    expect(find.text('Finds the edges, crops and straightens the receipt for you'), findsOneWidget);
    await t.tap(find.byIcon(Icons.document_scanner));
    expect(taps, 1);
    expect(t.hasRunningAnimations, isTrue, reason: 'the halo around the button');
    await t.pumpWidget(const SizedBox());
    handle.dispose();
  });

  testWidgets('with "reduce animations" on, the halo is still', (t) async {
    await t.pumpWidget(_wrap(() {}, reduceMotion: true));
    await t.pumpAndSettle();
    expect(t.hasRunningAnimations, isFalse);
  });

  for (final b in Brightness.values) {
    testWidgets('largest font size, ${b.name}: no overflow', (t) async {
      await t.pumpWidget(_wrap(() {}, scale: 2, reduceMotion: true, b: b));
      expect(t.takeException(), isNull);
    });
  }
}
