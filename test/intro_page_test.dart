// Tests for the first-run intro: the onboardingDone default, paging, Skip / Get started, reduced motion and large fonts.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/onboarding/intro_page.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/mascot.dart';

Widget _wrap(Widget home, {bool reduceMotion = false, double scale = 1, Brightness b = Brightness.light}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: reduceMotion, textScaler: TextScaler.linear(scale)),
          child: child!),
      home: home,
    );

/// A home screen with a button that opens the intro, counting how often it reports done.
Widget _launcher(void Function() onDone, {bool reduceMotion = false}) => _wrap(
    Builder(
        builder: (c) => Scaffold(
            body: TextButton(
                onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => IntroPage(onDone: onDone))),
                child: const Text('open')))),
    reduceMotion: reduceMotion);

void main() {
  group('onboardingDone', () {
    test('missing field (older and new accounts): not shown yet', () {
      expect(onboardingDone({}), isFalse);
      expect(onboardingDone({'name': 'Aisyah'}), isFalse);
      expect(onboardingDone(null), isFalse);
    });
    test('only true counts as shown', () {
      expect(onboardingDone({'onboardingDone': true}), isTrue);
      expect(onboardingDone({'onboardingDone': false}), isFalse);
      expect(onboardingDone({'onboardingDone': 'yes'}), isFalse);
    });
  });

  testWidgets('three pages with the mascot; Next goes on, the last one says Get started and hides Skip', (t) async {
    final handle = t.ensureSemantics();
    var done = 0;
    await t.pumpWidget(_launcher(() => done++));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Scan a receipt'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    expect(t.widget<Mascot>(find.byType(Mascot)).expression, MascotExpression.wink);
    // The reading mascot on page 2 keeps moving its eyes, so wait a fixed time instead of for everything to settle.
    await t.tap(find.text('Next'));
    await t.pump(); // the page animation starts on this frame
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('AI reads it for you'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(-500, 0)); // swiping works too
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Track and claim tax relief'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 3 of 3'), findsOneWidget);
    expect(find.text('Skip').hitTestable(), findsNothing);
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(done, 1);
    handle.dispose();
  });

  testWidgets('Skip closes it and records it as shown, once', (t) async {
    var done = 0;
    await t.pumpWidget(_launcher(() => done++));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Skip'));
    await t.pumpAndSettle();
    expect(find.byType(IntroPage), findsNothing);
    expect(done, 1);
  });

  testWidgets('with "reduce animations" on, Next jumps straight to the next page', (t) async {
    await t.pumpWidget(_launcher(() {}, reduceMotion: true));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pump();
    // Already exactly on page 2 after one frame: no slide.
    expect(t.widget<PageView>(find.byType(PageView)).controller!.page, 1);
    expect(find.text('AI reads it for you'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    testWidgets('largest font size, ${b.name}: no overflow on any page', (t) async {
      await t.pumpWidget(_wrap(IntroPage(onDone: () {}), scale: 2, b: b, reduceMotion: true));
      for (var i = 0; i < 2; i++) {
        expect(t.takeException(), isNull);
        await t.tap(find.text('Next'));
        await t.pump();
      }
      expect(t.takeException(), isNull);
    });
  }
}
