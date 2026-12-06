// Widget tests for the login screen: same fields and buttons, the mascot's reactions, the shake, and the morphing button.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/auth/login_screen.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/mascot.dart';
import 'package:keihi/widgets/morph_button.dart';

Widget _wrap(Brightness b, double scale, {bool reduceMotion = false, Widget home = const LoginScreen()}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: reduceMotion),
          child: child!),
      home: home,
    );

MascotExpression _mood(WidgetTester t) => t.widget<Mascot>(find.byType(Mascot)).expression;
Finder _field(String label) => find.widgetWithText(TextField, label);
// How far the form is shaken sideways (the Transform just above the login button).
double _shakeX(WidgetTester t) =>
    t.widget<Transform>(find.ancestor(of: find.byType(MorphButton), matching: find.byType(Transform)).first)
        .transform
        .getTranslation()
        .x;

void main() {
  testWidgets('log in: app name, tagline, fields and buttons', (t) async {
    await t.pumpWidget(_wrap(Brightness.light, 1));
    expect(find.text('Keihi'), findsOneWidget);
    expect(find.text('Track your spending from receipts'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
    await t.tap(find.text('No account? Register'));
    await t.pump();
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    testWidgets('${b.name}, largest font size: no overflow', (t) async {
      await t.pumpWidget(_wrap(b, 2));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the mascot reads along with the email, hides its eyes for the password and peeks when shown', (t) async {
    await t.pumpWidget(_wrap(Brightness.light, 1));
    expect(_mood(t), MascotExpression.idle);
    await t.tap(_field('Email'));
    await t.pump();
    expect(_mood(t), MascotExpression.reading);
    await t.tap(_field('Password'));
    await t.pump();
    expect(_mood(t), MascotExpression.hiding);
    await t.tap(find.byTooltip('Show password'));
    await t.pump();
    expect(_mood(t), MascotExpression.reading);
    await t.pumpWidget(const SizedBox()); // stop the mascot's loops
  });

  testWidgets('an error: worried mascot, a short shake, the same error text, red field', (t) async {
    await t.pumpWidget(_wrap(Brightness.light, 1));
    await t.tap(find.text('Log in'));
    await t.pump();
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(_mood(t), MascotExpression.worried);
    await t.pump(const Duration(milliseconds: 100));
    expect(_shakeX(t), isNot(0));
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(_field('Email'), 'a');
    await t.pump();
    expect(_mood(t), isNot(MascotExpression.worried), reason: 'typing clears the error');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('with "reduce animations" on: no shake and nothing keeps moving', (t) async {
    await t.pumpWidget(_wrap(Brightness.light, 1, reduceMotion: true));
    await t.tap(find.text('Log in'));
    await t.pump();
    expect(_mood(t), MascotExpression.worried);
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(_shakeX(t), 0);
    }
  });

  group('morphing button', () {
    Widget button(MorphState s, {VoidCallback? onPressed}) => _wrap(Brightness.light, 1,
        home: Scaffold(
            body: Padding(
                padding: const EdgeInsets.all(24),
                child: MorphButton(
                    state: s,
                    label: 'Log in',
                    busyLabel: 'Logging in',
                    doneLabel: 'Logged in',
                    onPressed: onPressed ?? () {}))));
    double width(WidgetTester t) => t.getSize(find.byType(FilledButton)).width;

    testWidgets('idle: full width with its label, and it can be pressed', (t) async {
      var pressed = 0;
      await t.pumpWidget(button(MorphState.idle, onPressed: () => pressed++));
      expect(width(t), 800 - 48);
      await t.tap(find.text('Log in'));
      expect(pressed, 1);
    });

    testWidgets('busy: shrinks to a circle with a spinner and cannot be pressed', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(button(MorphState.idle));
      await t.pumpWidget(button(MorphState.busy));
      await t.pump(const Duration(milliseconds: 100));
      expect(width(t), inExclusiveRange(MorphButton.circle, 800 - 48), reason: 'part way through the shrink');
      await t.pump(const Duration(milliseconds: 300));
      expect(width(t), MorphButton.circle);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Logging in'), findsOneWidget);
      expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      expect(t.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('done: a check', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(button(MorphState.done));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Logged in'), findsOneWidget);
      handle.dispose();
    });
  });
}
