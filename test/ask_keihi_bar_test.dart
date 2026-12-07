// Tests for the Ask Keihi bar on the Ledger: only the sparkle icon (no search icon), one button, tappable anywhere, 48 dp, largest text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/ask_keihi_bar.dart';

void main() {
  Widget wrap(VoidCallback onTap, {double scale = 1}) => MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
          child: Scaffold(body: Center(child: AskKeihiBar(onTap: onTap))),
        ),
      );

  testWidgets('a sparkle, no search icon; a tap anywhere on the bar opens the chat', (t) async {
    final handle = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(wrap(() => taps++));
    expect(find.byIcon(Icons.auto_awesome_outlined), findsOneWidget);
    expect(find.byIcon(Icons.search), findsNothing);
    expect(find.bySemanticsLabel('Ask Keihi about your spending'), findsOneWidget);
    final bar = t.getRect(find.byType(InkWell));
    expect(bar.height, greaterThanOrEqualTo(48));
    await t.tapAt(bar.centerRight - const Offset(12, 0)); // where the search icon was
    await t.tapAt(bar.centerLeft + const Offset(12, 0));
    expect(taps, 2);
    handle.dispose();
  });

  testWidgets('largest text: no overflow', (t) async {
    await t.pumpWidget(wrap(() {}, scale: 2));
    expect(t.takeException(), isNull);
  });
}
