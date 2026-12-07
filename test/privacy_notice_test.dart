// Widget tests for the privacy notice shown before the first scan and from Profile.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/profile/privacy_page.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/privacy_notice.dart';

Future<bool?> _open(WidgetTester t, {required bool askToContinue}) async {
  bool? result;
  await t.pumpWidget(MaterialApp(
      home: Builder(
          builder: (c) => TextButton(
              onPressed: () async => result = await showPrivacyNotice(c, askToContinue: askToContinue),
              child: const Text('open')))));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('before the first scan: Continue goes on, Cancel stops', (t) async {
    await _open(t, askToContinue: true);
    expect(find.text('Your receipts and privacy'), findsOneWidget);
    expect(find.textContaining('Gemini AI'), findsOneWidget);
    expect(find.textContaining('kept only on this phone'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('Your receipts and privacy'), findsNothing);
  });

  testWidgets('from Profile: only a Close button', (t) async {
    await _open(t, askToContinue: false);
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('Privacy screen: large title, every point once, word for word', (t) async {
    await t.pumpWidget(MaterialApp(theme: keihiTheme(KeihiColors.yellow, Brightness.light), home: const PrivacyPage()));
    expect(find.text('Privacy'), findsWidgets);
    expect(find.text('What happens to your receipt photos and details'), findsOneWidget);
    final used = [for (final (_, points) in kPrivacyGroups) for (final (_, i) in points) i]..sort();
    expect(used, List.generate(kPrivacyPoints.length, (i) => i));
    for (final p in kPrivacyPoints) {
      await t.scrollUntilVisible(find.text(p), 150, scrollable: find.byType(Scrollable).first);
    }
    expect(kPrivacyPoints.where((p) => p.contains('Settings > Delete account')), hasLength(1));
    expect(kPrivacyPoints.last, contains('only when you use Ask Keihi or monthly insights'));
  });

  testWidgets('Privacy screen at the largest text, dark: no overflow', (t) async {
    await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.dark),
        home: const MediaQuery(
            data: MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2.6)), child: PrivacyPage())));
    await t.scrollUntilVisible(find.text(kPrivacyPoints.last), 150, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
  });
}
