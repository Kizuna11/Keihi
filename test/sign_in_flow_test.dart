// Sign-in moment: the phase machine (idle, loading, success, error), first names, welcome texts, the overlay and the email tick.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/auth/login_screen.dart';
import 'package:keihi/screens/auth/sign_in_flow.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/mascot.dart';

Widget _app(Widget home, {bool reduce = false}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: reduce), child: child!),
      home: home,
    );

void main() {
  test('phases: idle, loading, success, and an error brings the form back', () {
    expect(signInPhase(busy: false, done: false, hasError: false), SignInPhase.idle);
    expect(signInPhase(busy: true, done: false, hasError: false), SignInPhase.loading);
    expect(signInPhase(busy: true, done: true, hasError: false), SignInPhase.success);
    expect(signInPhase(busy: false, done: true, hasError: false), SignInPhase.success);
    expect(signInPhase(busy: false, done: false, hasError: true), SignInPhase.error);
    expect(signInPhase(busy: true, done: false, hasError: true), SignInPhase.error);
  });

  test('first names and welcome texts, with and without a name', () {
    expect(firstNameOf('Aina Binti Ahmad'), 'Aina');
    expect(firstNameOf('  Wei  Jie '), 'Wei');
    expect(firstNameOf(null), '');
    expect(firstNameOf('   '), '');
    expect(welcomeText(register: false, firstName: 'Aina'), 'Welcome back, Aina');
    expect(welcomeText(register: false), 'Welcome back');
    expect(welcomeText(register: true, firstName: 'Aina'), 'Welcome to Keihi, Aina!');
    expect(welcomeText(register: true, firstName: ''), 'Welcome to Keihi!');
    expect(waitingText(register: false), 'Signing you in...');
    expect(waitingText(register: true), 'Creating your account...');
  });

  test('email format check for the tick', () {
    for (final ok in ['a@b.co', 'aina.ahmad@gmail.com', ' x@y.my ']) {
      expect(looksLikeEmail(ok), isTrue, reason: ok);
    }
    for (final bad in ['', 'aina', 'aina@', 'aina@gmail', 'a b@c.com', '@c.com']) {
      expect(looksLikeEmail(bad), isFalse, reason: bad);
    }
  });

  testWidgets('the moment: reading mascot while waiting, happy with the welcome on success', (t) async {
    await t.pumpWidget(_app(const Scaffold(body: AuthMoment(phase: SignInPhase.loading, register: false)), reduce: true));
    expect(find.text('Signing you in...'), findsOneWidget);
    expect(t.widget<Mascot>(find.byType(Mascot)).expression, MascotExpression.reading);
    await t.pumpWidget(_app(
        const Scaffold(body: AuthMoment(phase: SignInPhase.success, register: true, firstName: 'Aina')),
        reduce: true));
    expect(find.text('Welcome to Keihi, Aina!'), findsOneWidget);
    expect(t.widget<Mascot>(find.byType(Mascot)).expression, MascotExpression.happy);
  });

  testWidgets('the moment shows nothing when idle or after an error', (t) async {
    for (final p in [SignInPhase.idle, SignInPhase.error]) {
      await t.pumpWidget(_app(Scaffold(body: AuthMoment(phase: p, register: false)), reduce: true));
      expect(find.byType(Mascot), findsNothing);
    }
  });

  testWidgets('login: the email gets a green tick once it looks right; no overlay while idle', (t) async {
    await t.pumpWidget(_app(const LoginScreen(), reduce: true));
    expect(find.bySemanticsLabel('Email looks right'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Email'), 'aina@gmail.com');
    await t.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.byType(AuthMoment), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Email'), 'aina@');
    await t.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('reduce animations: the form is in place at once', (t) async {
    await t.pumpWidget(_app(const LoginScreen(), reduce: true));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });
}
