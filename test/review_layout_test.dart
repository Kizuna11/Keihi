// Widget tests for the review screen's checks area (open when there are warnings) and tax relief summary.
import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/review_sections.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/mascot.dart';

Widget _wrap(Widget w, {double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: SingleChildScrollView(child: w)),
      ),
    );

const _banner = AiBanner(fromAi: false, aiBusy: true);

void main() {
  testWidgets('with warnings: open, shows the count and its contents', (t) async {
    await t.pumpWidget(_wrap(const ChecksPanel(initiallyOpen: true, summary: '2 warnings', children: [_banner])));
    expect(find.text('Checks'), findsOneWidget);
    expect(find.text('2 warnings'), findsOneWidget);
    expect(find.text('AI is busy, please try again or edit manually.'), findsOneWidget);
    expect(t.getSemantics(find.text('Checks')).flagsCollection.isExpanded, Tristate.isTrue);
  });

  testWidgets('nothing to look at: closed, and a tap opens it', (t) async {
    await t.pumpWidget(_wrap(const ChecksPanel(initiallyOpen: false, children: [_banner])));
    expect(find.text('Source: fallback'), findsNothing);
    await t.tap(find.text('Checks'));
    await t.pumpAndSettle();
    expect(find.text('Source: fallback'), findsOneWidget);
  });

  testWidgets('tax relief summary: total of the tagged items and the same notes', (t) async {
    await t.pumpWidget(_wrap(const ReliefSummary(items: [
      TxnItem(name: 'Book', price: 30, relief: 'Lifestyle'),
      TxnItem(name: 'Milo', price: 5),
      TxnItem(name: 'Racket', price: 120.5, relief: 'Sports'),
    ], reliefRemembered: true)));
    expect(find.text('Tax relief items: RM 150.50'), findsOneWidget);
    expect(find.text('Some tax relief tags are from your past receipts at this store.'), findsOneWidget);
    expect(find.text('Tap an item to change its tax relief.'), findsOneWidget);
  });

  testWidgets('largest font size: checks and a form group do not overflow', (t) async {
    await t.pumpWidget(_wrap(
        const Column(children: [
          ChecksPanel(initiallyOpen: true, summary: '3 warnings', children: [_banner]),
          ReviewGroup(title: 'Store and date', children: [Text('x')]),
        ]),
        scale: 2));
    expect(t.takeException(), isNull);
  });

  testWidgets('AI failed: the worried mascot; AI worked: no mascot', (t) async {
    await t.pumpWidget(_wrap(_banner));
    expect(t.widget<Mascot>(find.byType(Mascot)).expression, MascotExpression.worried);
    await t.pumpWidget(_wrap(const AiBanner(fromAi: true, source: 'gemini')));
    expect(find.byType(Mascot), findsNothing);
  });
}
