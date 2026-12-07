// Tests for the appearance settings: safe defaults when textScale and uiStyle are missing, the change list, the
// text scaler and the UI style tokens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/appearance.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  tearDown(() => Radii.style = UiStyle.rounded);

  test('missing fields: Match phone, Yellow, Default text, Rounded (an older profile looks as before)', () {
    final a = AppearanceSettings.fromProfile({});
    expect(a.mode, ThemeMode.system);
    expect(a.color, kDefaultThemeColor);
    expect(a.textSize, TextSize.normal);
    expect(a.style, UiStyle.rounded);
    expect(AppearanceSettings.fromProfile(null), a);
  });

  test('unknown values fall back to the defaults', () {
    final a = AppearanceSettings.fromProfile({'themeColor': 'Rainbow', 'textScale': 'huge', 'uiStyle': 3});
    expect(a, const AppearanceSettings());
  });

  test('saved values are read, and toProfile writes the same field names back', () {
    final p = {'themeMode': 'dark', 'themeColor': 'Indigo', 'textScale': 'extraLarge', 'uiStyle': 'crisp'};
    final a = AppearanceSettings.fromProfile(p);
    expect(a.mode, ThemeMode.dark);
    expect(a.textSize, TextSize.extraLarge);
    expect(a.style, UiStyle.crisp);
    expect(a.toProfile(), p);
  });

  test('summary for the Settings row', () {
    expect(const AppearanceSettings(color: 'Indigo').summary, 'Indigo · Default text · Rounded');
  });

  test('changes: none when equal, one line per changed field', () {
    const saved = AppearanceSettings(mode: ThemeMode.light, color: 'Indigo');
    expect(saved.changesFrom(saved), isEmpty);
    final draft = saved.copyWith(color: 'Pink', textSize: TextSize.large, style: UiStyle.soft, mode: ThemeMode.dark);
    expect(draft.changesFrom(saved), [
      'Mode: Light to Dark',
      'Theme color: Indigo to Pink',
      'Text size: Default to Large',
      'UI style: Rounded to Soft',
    ]);
  });

  test('text sizes increase, and the scaler multiplies the phone setting', () {
    final f = TextSize.values.map((e) => e.factor).toList();
    expect(f, [...f]..sort());
    expect(TextSize.normal.factor, 1);
    expect(const KeihiTextScaler(TextScaler.linear(2), 1.3).scale(10), closeTo(26, 0.001));
  });

  test('UI style drives the radius tokens and the theme; Rounded is the old 12 / 20 / 28', () {
    expect([Radii.s, Radii.m, Radii.l], [12, 20, 28]);
    Radii.style = UiStyle.crisp;
    expect(Radii.small, const BorderRadius.all(Radius.circular(6)));
    final card = keihiTheme(KeihiColors.yellow, Brightness.light).cardTheme.shape! as RoundedRectangleBorder;
    expect(card.borderRadius, const BorderRadius.all(Radius.circular(10)));
    Radii.style = UiStyle.soft;
    final soft = keihiTheme(KeihiColors.yellow, Brightness.light);
    expect((soft.cardTheme.shape! as RoundedRectangleBorder).side, BorderSide.none);
    expect(soft.cardTheme.elevation, greaterThan(0));
    for (final s in UiStyle.values) {
      expect(s.s < s.m && s.m < s.l, isTrue, reason: s.name);
    }
  });
}
