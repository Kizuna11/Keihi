// Tests for the researcher results: only the researcher's account sees the row, the totals and filters, the
// Chapter 4 tables, the load error, and no overflow at the largest text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/user_testing.dart';
import 'package:keihi/models/user_testing_text.dart';
import 'package:keihi/screens/testing/help_improve_group.dart';
import 'package:keihi/screens/testing/results_page.dart';
import 'package:keihi/theme/keihi_theme.dart';

final _responses = [
  const UtResponse({
    'type': 'usability',
    'participantCode': 'P01',
    'group': 'beta',
    'role': 'student',
    'sus': [5, 1, 5, 1, 5, 1, 5, 1, 5, 1],
    'psm1': [5, 5, 5, 5, 5, 5, 5, 5],
    'tasks': [
      {'task': 2, 'outcome': 'done', 'stuck': 0, 'ease': 5, 'timeMs': 20000},
    ],
    'liked': 'Fast scanning',
  }),
  const UtResponse({
    'type': 'usability',
    'participantCode': 'P02',
    'group': 'alpha',
    'sus': [3, 3, 3, 3, 3, 3, 3, 3, 3, 3],
    'psm1': [3, 3, 3, 3, 3, 3, 3, 3],
    'tasks': [],
  }),
  const UtResponse({'type': 'quick', 'participantCode': 'P01', 'group': 'beta', 'rating': 4, 'category': 'ledger'}),
  const UtResponse({
    'type': 'heuristic',
    'participantCode': 'E01',
    'group': 'alpha',
    'issues': [
      {'heuristic': 3, 'screen': 'Review', 'text': 'No undo after delete', 'severity': 4, 'recommendation': 'Add undo'},
    ],
  }),
];

Widget _app(Widget home, {double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: home,
    );

void main() {
  testWidgets('the results row shows only for the researcher uid', (t) async {
    await t.pumpWidget(_app(const Scaffold(body: SingleChildScrollView(child: HelpImproveGroup(uid: 'someone')))));
    expect(find.text(UtText.resultsTitle), findsNothing);
    await t.pumpWidget(_app(const Scaffold(
        body: SingleChildScrollView(child: HelpImproveGroup(uid: 'r1', researcherUid: 'r1')))));
    expect(find.text(UtText.resultsTitle), findsOneWidget);
    await t.pumpWidget(_app(const Scaffold(body: SingleChildScrollView(child: HelpImproveGroup())))); // signed out
    expect(find.text(UtText.resultsTitle), findsNothing);
  });

  testWidgets('totals, a filter, the heuristic list and the Chapter 4 tables', (t) async {
    await t.pumpWidget(_app(const ResultsView(responses: [])));
    expect(find.text(UtText.noData), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(_app(ResultsView(responses: _responses)));
    expect(find.text('75.0 · Pass'), findsOneWidget); // mean SUS of 100 and 50
    expect(find.text(UtText.susTarget), findsOneWidget);
    await t.tap(find.widgetWithText(ChoiceChip, 'Alpha'));
    await t.pump();
    expect(find.text('50.0 · Fail'), findsOneWidget);
    await t.tap(find.widgetWithText(ChoiceChip, 'All').first);
    await t.pump();
    await t.scrollUntilVisible(find.text(UtText.allIssues), 300,
        scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await t.pump();
    expect(find.textContaining('Recommendation: Add undo', findRichText: true), findsWidgets);
    await t.tap(find.byTooltip(UtText.chapterTables));
    await t.pumpAndSettle();
    expect(find.textContaining('SUS score\t>= 70\t75.0\tPass'), findsOneWidget);
    expect(find.textContaining('H3 User Control and Freedom\t1\t4\tNo undo after delete\tAdd undo'), findsOneWidget);
    expect(find.text(UtText.copy), findsNWidgets(3));
  });

  testWidgets('a failed load says so gently and can try again', (t) async {
    var calls = 0;
    await t.pumpWidget(_app(ResultsPage(load: () async {
      calls++;
      if (calls == 1) throw StateError('permission-denied');
      return _responses;
    })));
    await t.pumpAndSettle();
    expect(find.text(UtText.loadFailed), findsOneWidget);
    await t.tap(find.text(UtText.retry));
    await t.pumpAndSettle();
    expect(find.text('75.0 · Pass'), findsOneWidget);
  });

  testWidgets('largest text, small phone: no overflow', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(ResultsView(responses: _responses), scale: 2));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
