// Tests for Profile's quick row (Learned stores and Tax relief only; Privacy and the intro are rows under Account)
// and the Edit details sheet's soft fields.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/profile/edit_details_sheet.dart';
import 'package:keihi/screens/profile/profile_sections.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  testWidgets('quick row: Learned stores and Tax relief, no Privacy or Intro', (t) async {
    await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: const Scaffold(body: ProfileQuickTiles())));
    expect(find.text('Learned stores'), findsOneWidget);
    expect(find.text('Tax relief'), findsOneWidget);
    expect(find.text('Privacy'), findsNothing);
    expect(find.text('Intro'), findsNothing);
    expect(ProfileQuickTiles.labels, ['Learned stores', 'Tax relief']);
  });

  Widget details(
          {Color accent = KeihiColors.yellow,
          Brightness b = Brightness.light,
          double scale = 1,
          Map<String, dynamic> profile = const {'name': 'Aina'},
          List<Map<String, dynamic>>? saved}) =>
      MaterialApp(
        theme: keihiTheme(accent, b),
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showModalBottomSheet<void>(
                    context: c,
                    isScrollControlled: true,
                    builder: (_) => EditDetailsSheet(profile: profile, save: (m) async => saved?.add(m))),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

  Future<void> open(WidgetTester t) async {
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  testWidgets('Edit details: filled, no outline, 14 dp corners, RM always showing', (t) async {
    await t.pumpWidget(details());
    await open(t);
    final card = Theme.of(t.element(find.byType(EditDetailsSheet))).colorScheme;
    for (final f in t.widgetList<TextField>(find.byType(TextField))) {
      final d = f.decoration!;
      expect(d.filled, isTrue);
      expect(d.fillColor, card.surfaceContainerHigh);
      expect((d.enabledBorder! as OutlineInputBorder).borderSide, BorderSide.none);
      expect((d.enabledBorder! as OutlineInputBorder).borderRadius, const BorderRadius.all(Radius.circular(14)));
      expect((d.focusedBorder! as OutlineInputBorder).borderSide.color, card.primary, reason: 'focus still shows');
    }
    expect(find.text('RM'), findsOneWidget, reason: 'shown while the budget is empty');
    expect(find.text('Monthly budget'), findsOneWidget);
    expect(find.text('Aina'), findsOneWidget);
  });

  testWidgets('Edit details: Save writes the same fields as the old form and closes', (t) async {
    final saved = <Map<String, dynamic>>[];
    await t.pumpWidget(details(profile: {'name': 'Aina', 'monthlyBudget': 1500}, saved: saved));
    await open(t);
    expect(find.text('1500.00'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '  Aina Z  ');
    await t.enterText(find.byType(TextField).last, 'abc');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(saved, [
      {'name': 'Aina Z', 'monthlyBudget': 0.0}
    ]);
    expect(find.byType(EditDetailsSheet), findsNothing);
    expect(EditDetailsSheet.valuesOf('A', '12.5'), {'name': 'A', 'monthlyBudget': 12.5});
  });

  testWidgets('Edit details at the largest font size, every accent, light and dark: no overflow', (t) async {
    for (final accent in kThemeColors.values) {
      for (final b in Brightness.values) {
        await t.pumpWidget(details(accent: accent, b: b, scale: 2.6));
        await open(t);
        expect(t.takeException(), isNull);
        Navigator.of(t.element(find.byType(EditDetailsSheet))).pop();
        await t.pumpAndSettle();
      }
    }
  });
}
