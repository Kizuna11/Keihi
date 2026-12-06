// Widget tests for the login screen layout: same fields and buttons, at the largest font size in light and dark.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/auth/login_screen.dart';
import 'package:keihi/theme/keihi_theme.dart';

Widget _wrap(Brightness b, double scale) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: const LoginScreen(),
    );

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
}
