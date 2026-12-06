// Widget tests for the cold-start intro: shown once, leaves when the app is ready (never past 1.5 s), tap skips, still with reduced motion.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/widgets/cold_start_intro.dart';

Widget _app({bool reduceMotion = false, double scale = 1}) => MediaQuery(
      data: MediaQueryData(size: const Size(360, 740), disableAnimations: reduceMotion, textScaler: TextScaler.linear(scale)),
      child: const ColdStartIntro(child: MaterialApp(home: Scaffold(body: Text('Ledger')))),
    );

final _intro = find.bySemanticsLabel('Keihi is starting');

void main() {
  setUp(ColdStartIntro.reset);

  testWidgets('leaves once the app is ready and the wink has played', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app());
    expect(_intro, findsOneWidget);
    expect(find.text('Ledger'), findsOneWidget); // the app is built underneath straight away
    ColdStartIntro.markReady();
    await t.pump(const Duration(milliseconds: 300));
    expect(_intro, findsOneWidget, reason: 'not before the minimum, so a fast start does not flash it');
    await t.pump(ColdStartIntro.minimum);
    await t.pumpAndSettle();
    expect(_intro, findsNothing);
    handle.dispose();
  });

  testWidgets('never stays longer than 1.5 seconds, even if the app is slow', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app());
    for (var ms = 0; ms < 1000; ms += 50) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(_intro, findsOneWidget);
    for (var ms = 1000; ms < ColdStartIntro.maximum.inMilliseconds + 50; ms += 50) {
      await t.pump(const Duration(milliseconds: 50)); // frame by frame, as on a phone
    }
    expect(_intro, findsNothing);
    handle.dispose();
  });

  testWidgets('a tap skips it', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app());
    await t.pump(const Duration(milliseconds: 100));
    await t.tapAt(const Offset(180, 370));
    await t.pumpAndSettle();
    expect(_intro, findsNothing);
    handle.dispose();
  });

  testWidgets('only on a cold start: not shown when the app is rebuilt', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app());
    await t.pump(ColdStartIntro.maximum);
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app());
    expect(_intro, findsNothing);
    handle.dispose();
  });

  testWidgets('with "reduce animations" on: nothing moves, and it leaves as soon as the app is ready', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app(reduceMotion: true));
    expect(t.hasRunningAnimations, isFalse);
    expect(_intro, findsOneWidget);
    ColdStartIntro.markReady();
    await t.pump();
    await t.pump();
    expect(_intro, findsNothing);
    handle.dispose();
  });

  testWidgets('largest font size: no overflow', (t) async {
    await t.pumpWidget(_app(scale: 2));
    await t.pump(const Duration(milliseconds: 900));
    expect(t.takeException(), isNull);
    await t.pump(ColdStartIntro.maximum);
    await t.pumpAndSettle();
  });

  testWidgets('leaving keeps the app underneath as it is: its state and stream subscriptions survive', (t) async {
    final auth = StreamController<bool>.broadcast();
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(360, 740)),
      child: ColdStartIntro(
        child: StreamBuilder<bool>(
          stream: auth.stream,
          builder: (c, s) => MaterialApp(home: Text(s.data == true ? 'Ledger' : 'Login')),
        ),
      ),
    ));
    final before = t.state(find.byType(StreamBuilder<bool>));
    ColdStartIntro.markReady();
    await t.pump(ColdStartIntro.maximum);
    await t.pumpAndSettle();
    expect(_intro, findsNothing);
    expect(t.state(find.byType(StreamBuilder<bool>)), same(before), reason: 'not rebuilt from scratch');
    auth.add(true);
    await t.pump(); // the event arrives
    await t.pump(); // the app rebuilds
    expect(find.text('Ledger'), findsOneWidget);
    await auth.close();
  });
}
