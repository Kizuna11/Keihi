// Tests for Profile's quick row (Learned stores and Tax relief only; Privacy and the intro are rows under Account)
// and the soft Details fields.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

  Widget details({Color accent = KeihiColors.yellow, Brightness b = Brightness.light, double scale = 1, VoidCallback? onSave}) =>
      MaterialApp(
        theme: keihiTheme(accent, b),
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: DetailsSection(
                  name: TextEditingController(text: 'Aina'), budget: TextEditingController(), onSave: onSave ?? () {}),
            ),
          ),
        ),
      );

  testWidgets('Details: filled, no outline, 14 dp corners, RM always showing, Save saves', (t) async {
    var saved = 0;
    await t.pumpWidget(details(onSave: () => saved++));
    final card = Theme.of(t.element(find.byType(DetailsSection))).colorScheme;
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
    await t.tap(find.text('Save'));
    expect(saved, 1);
  });

  testWidgets('Details at the largest font size, every accent, light and dark: no overflow', (t) async {
    for (final accent in kThemeColors.values) {
      for (final b in Brightness.values) {
        await t.pumpWidget(details(accent: accent, b: b, scale: 2));
        expect(t.takeException(), isNull);
      }
    }
  });
}
