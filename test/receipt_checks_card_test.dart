// Widget tests for the review screen's number checks card (UC07): messages and the one-tap total pick.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/scan/receipt_checks_card.dart';
import 'package:keihi/services/receipt_validator.dart';

Widget _wrap(Widget w) => MaterialApp(home: Scaffold(body: w));

void main() {
  testWidgets('no warnings: shows nothing', (t) async {
    await t.pumpWidget(_wrap(ReceiptChecksCard(warnings: const [], currentTotal: 10, onPickTotal: (_) {})));
    expect(find.text('Check the numbers'), findsNothing);
  });

  testWidgets('shows the message with the numbers', (t) async {
    const w = ReceiptWarning(WarningKind.sumVsTotal, WarningSeverity.warning,
        'Items add up to RM 23.40 but the total is RM 25.40.');
    await t.pumpWidget(_wrap(ReceiptChecksCard(warnings: const [w], currentTotal: 25.40, onPickTotal: (_) {})));
    expect(find.text('Check the numbers'), findsOneWidget);
    expect(find.text('Items add up to RM 23.40 but the total is RM 25.40.'), findsOneWidget);
  });

  testWidgets('AI and OCR disagree: one tap picks the total row', (t) async {
    double? picked;
    const w = ReceiptWarning(WarningKind.ocrDisagrees, WarningSeverity.warning, 'They differ.',
        aiTotal: 25.00, ocrTotal: 22.50);
    await t.pumpWidget(_wrap(ReceiptChecksCard(warnings: const [w], currentTotal: 25.00, onPickTotal: (v) => picked = v)));
    expect(find.text('AI: RM 25.00'), findsOneWidget);
    await t.tap(find.text('Total row: RM 22.50'));
    expect(picked, 22.50);
  });
}
