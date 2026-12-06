// Widget tests for the privacy notice shown before the first scan and from Profile.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
