// Tests for the Appearance screen: the change counter, Discard, Review > Apply, the app-wide preview, asking before
// leaving with unsaved changes, 48 dp targets and the largest text size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/screens/profile/appearance_editor.dart';
import 'package:keihi/screens/profile/appearance_page.dart';
import 'package:keihi/theme/appearance.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  group('editor', () {
    const saved = AppearanceSettings(mode: ThemeMode.light, color: 'Indigo');

    test('counts changes and discards back to the saved settings', () {
      final e = AppearanceEditor(saved);
      expect(e.changeCount, 0);
      expect(e.preview, isNull);
      e.edit((d) => d.copyWith(color: 'Pink'));
      e.edit((d) => d.copyWith(textSize: TextSize.large));
      expect(e.changeCount, 2);
      expect(e.preview, e.draft);
      e.edit((d) => d.copyWith(color: 'Indigo')); // changed back: no longer a change
      expect(e.changes, ['Text size: Default to Large']);
      e.discard();
      expect(e.draft, saved);
      expect(e.changeCount, 0);
      expect(e.preview, isNull);
    });

    test('apply: no changes left at once, still previewed until the profile has it', () {
      final e = AppearanceEditor(saved);
      e.edit((d) => d.copyWith(style: UiStyle.crisp));
      expect(e.apply(), {'themeMode': 'light', 'themeColor': 'Indigo', 'textScale': 'normal', 'uiStyle': 'crisp'});
      expect(e.changeCount, 0);
      expect(e.preview?.style, UiStyle.crisp);
      e.savedChanged(saved.copyWith(style: UiStyle.crisp));
      expect(e.preview, isNull);
      expect(e.changeCount, 0);
    });

    test('an untouched draft follows a profile change; an edited one keeps its edits', () {
      final e = AppearanceEditor(saved);
      e.savedChanged(saved.copyWith(color: 'Green'));
      expect(e.draft.color, 'Green');
      e.edit((d) => d.copyWith(textSize: TextSize.small));
      e.savedChanged(saved.copyWith(color: 'Teal'));
      expect(e.draft.color, 'Green');
      expect(e.draft.textSize, TextSize.small);
    });
  });

  group('screen', () {
    late List<Map<String, dynamic>> saves;
    late ValueNotifier<AppearanceSettings?> preview;
    setUp(() {
      saves = [];
      preview = ValueNotifier(null);
    });

    Widget app({double scale = 1, Color accent = KeihiColors.yellow, Brightness b = Brightness.light}) => MaterialApp(
          theme: keihiTheme(accent, b),
          home: MediaQuery(
            data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
            child: Builder(
              builder: (c) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                      c,
                      MaterialPageRoute<void>(
                          builder: (_) => AppearanceView(
                              saved: const AppearanceSettings(color: 'Indigo'),
                              save: (m) async => saves.add(m),
                              preview: preview))),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );

    Future<void> open(WidgetTester t, {double scale = 1, Color accent = KeihiColors.yellow, Brightness b = Brightness.light}) async {
      await t.pumpWidget(const SizedBox()); // a fresh navigator each time
      await t.pumpWidget(app(scale: scale, accent: accent, b: b));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    Future<void> tapVisible(WidgetTester t, Finder f) async {
      await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    testWidgets('title, subtitle and the chosen colour name; no bar until something changes', (t) async {
      await open(t);
      expect(find.text('Appearance'), findsWidgets);
      expect(find.text('Every change previews instantly.'), findsOneWidget);
      expect(find.text('Indigo'), findsOneWidget);
      expect(find.text('Discard'), findsNothing);
    });

    testWidgets('a change shows the bar, previews app-wide; Discard reverts', (t) async {
      await open(t);
      await tapVisible(t, find.byKey(const ValueKey('swatch-Pink')));
      expect(find.text('1 change'), findsOneWidget);
      expect(preview.value?.color, 'Pink');
      await tapVisible(t, find.bySemanticsLabel('Text size Large'));
      expect(find.text('2 changes'), findsOneWidget);
      await t.tap(find.text('Discard'));
      await t.pumpAndSettle();
      expect(find.text('Discard'), findsNothing);
      expect(preview.value, isNull);
      expect(saves, isEmpty);
    });

    testWidgets('Review lists each change; Apply saves the profile fields', (t) async {
      await open(t);
      await tapVisible(t, find.byKey(const ValueKey('swatch-Pink')));
      await tapVisible(t, find.bySemanticsLabel('UI style Soft'));
      await t.tap(find.text('Review'));
      await t.pumpAndSettle();
      expect(find.text('Theme color: Indigo to Pink'), findsOneWidget);
      expect(find.text('UI style: Rounded to Soft'), findsOneWidget);
      await t.tap(find.text('Apply'));
      await t.pumpAndSettle();
      expect(saves.single, {'themeMode': 'system', 'themeColor': 'Pink', 'textScale': 'normal', 'uiStyle': 'soft'});
      expect(find.text('Discard'), findsNothing);
      expect(preview.value?.color, 'Pink', reason: 'kept until the profile has the new values');
    });

    testWidgets('leaving with changes asks "Discard changes?"; Discard leaves and clears the preview', (t) async {
      await open(t);
      await tapVisible(t, find.byKey(const ValueKey('swatch-Green')));
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Discard'));
      await t.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(preview.value, isNull);
    });

    testWidgets('leaving without changes does not ask', (t) async {
      await open(t);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('swatches and choices are at least 48 dp', (t) async {
      await open(t);
      for (final k in kThemeColors.keys) {
        final s = t.getSize(find.byKey(ValueKey('swatch-$k')));
        expect(s.width >= 48 && s.height >= 48, isTrue, reason: k);
      }
      for (final l in ['Text size Small', 'UI style Crisp']) {
        await t.scrollUntilVisible(find.bySemanticsLabel(l), 150, scrollable: find.byType(Scrollable).first);
        expect(t.getSize(find.bySemanticsLabel(l)).height, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('largest text, every accent, light and dark: no overflow, with the bar showing', (t) async {
      for (final accent in kThemeColors.values) {
        for (final b in Brightness.values) {
          await open(t, scale: 2.6, accent: accent, b: b);
          await tapVisible(t, find.bySemanticsLabel('UI style Crisp'));
          expect(t.takeException(), isNull);
        }
      }
    });
  });
}
