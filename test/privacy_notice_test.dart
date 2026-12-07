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
    expect(find.textContaining("Google's AI (Gemini)"), findsOneWidget);
    expect(find.textContaining('saved on this phone only'), findsOneWidget);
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
    expect(kPrivacyPoints.where((p) => p.contains('Go to Settings, then Delete account')), hasLength(1));
    expect(kPrivacyPoints.last, contains('Delete account'));
    // The headings, in order.
    expect([for (final (label, _) in kPrivacyGroups) label],
        ['When you scan', 'Stays on your phone', 'Saved online', "We don't keep", 'When you ask Keihi', 'Your choice']);
  });

  test('every fact from before is still there, in plain words', () {
    final all = kPrivacyPoints.join(' ');
    for (final fact in [
      "Google's AI (Gemini)", // the photo is read by Gemini
      'The words Keihi reads from the photo', // the OCR text goes too
      'stores you saved before', // learned stores go with a scan
      'PDF', // imported PDFs
      'never uploaded', // the kept copy stays on the phone
      'delete the receipt or uninstall Keihi',
      'Only you can see them',
      'Staff names, member numbers and card digits are not kept',
      'Ask Keihi or monthly insights',
      'No photos. No email.',
      'Delete account',
    ]) {
      expect(all, contains(fact), reason: fact);
    }
    // Short sentences: none longer than 30 words.
    for (final sentence in all.split(RegExp(r'(?<=[.!?])\s+'))) {
      expect(sentence.split(' ').length, lessThanOrEqualTo(30), reason: sentence);
    }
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
