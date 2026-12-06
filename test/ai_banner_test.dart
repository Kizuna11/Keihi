// Widget tests for the review screen's AI banner: model name, fallback and the "AI is busy" message.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/scan/review_sections.dart';

Widget _wrap(Widget w) => MaterialApp(home: Scaffold(body: w));

void main() {
  testWidgets('shows the model that filled in the receipt', (t) async {
    await t.pumpWidget(_wrap(const AiBanner(fromAi: true, source: 'gemini-3.6-flash')));
    expect(find.text('Filled in by AI. Please check the details before saving.'), findsOneWidget);
    expect(find.text('Source: gemini-3.6-flash'), findsOneWidget);
  });

  testWidgets('every model failed: says AI is busy', (t) async {
    await t.pumpWidget(_wrap(const AiBanner(fromAi: false, aiBusy: true)));
    expect(find.text('AI is busy, please try again or edit manually.'), findsOneWidget);
    expect(find.text('Source: fallback'), findsOneWidget);
  });

  testWidgets('other AI errors keep the existing fallback message', (t) async {
    await t.pumpWidget(_wrap(const AiBanner(fromAi: false)));
    expect(find.textContaining('AI couldn\'t read this receipt'), findsOneWidget);
  });

  testWidgets('shows why the AI failed', (t) async {
    await t.pumpWidget(_wrap(const AiBanner(fromAi: false, aiError: 'Firebase App Check turned the request down.')));
    expect(find.text('Reason: Firebase App Check turned the request down.'), findsOneWidget);
  });
}
