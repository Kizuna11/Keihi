// Tests for the expert review: the header (evaluator code, date, product), each heuristic with its questions, an
// issue with screen, severity and recommendation, "No issue found", and the response that is sent.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/user_testing_text.dart';
import 'package:keihi/screens/testing/expert_review_page.dart';
import 'package:keihi/screens/testing/testing_widgets.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/user_testing.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  testWidgets('heuristics one per screen; an issue and "No issue found"; sent with the evaluator code', (t) async {
    final sent = <Map<String, dynamic>>[];
    UserTesting.instance =
        UserTesting(store: DeviceStore.memory(), deviceModel: () async => 'Test', send: (d) async => sent.add(d));
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
      home: const ExpertReviewPage(),
    ));
    await t.pumpAndSettle();
    expect(find.text('${UtText.productLabel}: Keihi'), findsOneWidget);
    expect(find.textContaining(UtText.dateLabel), findsOneWidget);
    await t.tap(find.text(UtText.beginReview));
    await t.pump();
    expect(find.text(UtText.codeError), findsOneWidget, reason: 'an evaluator code first');
    await t.enterText(find.widgetWithText(TextField, UtText.evaluatorCode), 'e01');
    await t.tap(find.text(UtText.beginReview));
    await t.pumpAndSettle();

    final (name, description, questions) = UtText.heuristics.first;
    expect(find.text(name), findsOneWidget);
    expect(find.text(description), findsOneWidget);
    for (final q in questions) {
      expect(find.text(q), findsOneWidget);
    }
    expect(find.text(UtText.stepOf(2, 11)), findsOneWidget);
    final next = find.widgetWithText(FilledButton, UtText.next);
    expect(t.widget<FilledButton>(next).onPressed, isNull, reason: 'tick No issue found or add an issue');

    await t.tap(find.text(UtText.addIssue));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, UtText.issueText), 'No progress while reading');
    await t.enterText(find.widgetWithText(TextField, UtText.recommendation), 'Show a progress bar');
    final major = find.text('3  ${UtText.severities[3].$1} (${UtText.severities[3].$2})');
    await t.ensureVisible(major);
    await t.tap(major);
    await t.tap(find.text(UtText.saveIssue));
    await t.pumpAndSettle();
    expect(find.text('No progress while reading'), findsOneWidget);
    await t.ensureVisible(find.widgetWithText(FilledButton, UtText.next));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, UtText.next));
    await t.pumpAndSettle();

    for (var h = 2; h <= 10; h++) {
      expect(find.text(UtText.heuristics[h - 1].$1), findsOneWidget);
      await t.ensureVisible(find.widgetWithText(BigChoice, UtText.noIssue));
      await t.tap(find.widgetWithText(BigChoice, UtText.noIssue));
      await t.pump();
      final go = find.widgetWithText(FilledButton, h == 10 ? UtText.sendReview : UtText.next);
      await t.ensureVisible(go);
      await t.pumpAndSettle();
      await t.tap(go);
      await t.pumpAndSettle();
    }
    expect(find.text(UtText.thanksTitle), findsOneWidget);
    final d = sent.single;
    expect(d['type'], 'heuristic');
    expect(d['participantCode'], 'E01');
    expect(d['product'], 'Keihi');
    expect(d['noIssue'], [2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(d['issues'], [
      {
        'heuristic': 1,
        'screen': 'Home',
        'text': 'No progress while reading',
        'severity': 3,
        'recommendation': 'Show a progress bar',
      },
    ]);
    expect(d['maxSeverity'], 3);
  });

  test('the strings file has all 10 heuristics with questions, and the 0 to 4 severity scale', () {
    expect(UtText.heuristics, hasLength(10));
    expect(UtText.heuristics.every((h) => h.$3.isNotEmpty && h.$2.isNotEmpty), isTrue);
    expect(UtText.severities, hasLength(5));
    expect(UtText.screens, containsAll(['Home', 'Scan', 'Review', 'Settings', 'Sign in', 'Other']));
  });
}
