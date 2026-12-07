// Three-colour system: SURFACE, INK and ACCENT reach text contrast, and the accent setting changes only the accent.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/contrast.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  test('INK on ACCENT, INK on SURFACE and cream on the dark surface reach 4.5:1', () {
    expect(contrastRatio(KeihiColors.ink, KeihiColors.accent), greaterThanOrEqualTo(kTextContrast));
    expect(contrastRatio(KeihiColors.ink, KeihiColors.surface), greaterThanOrEqualTo(kTextContrast));
    expect(contrastRatio(KeihiColors.cream, KeihiColors.surfaceDark), greaterThanOrEqualTo(kTextContrast));
  });

  test('contrastRatio is symmetric and runs from 1 to 21', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(Colors.white, Colors.black), closeTo(21, 0.01));
    expect(contrastRatio(KeihiColors.ink, KeihiColors.ink), closeTo(1, 0.001));
  });

  test('status colours are readable on their surface', () {
    for (final c in [KeihiColors.goodLight, KeihiColors.warnLight]) {
      expect(contrastRatio(c, KeihiColors.surface), greaterThanOrEqualTo(kTextContrast));
    }
    for (final c in [KeihiColors.goodDark, KeihiColors.warnDark]) {
      expect(contrastRatio(c, KeihiColors.surfaceDark), greaterThanOrEqualTo(kTextContrast));
    }
  });

  test('two themes from the same accent are equal (no theme animation on rebuild)', () {
    for (final c in kThemeColors.values) {
      for (final b in Brightness.values) {
        expect(keihiTheme(c, b), keihiTheme(c, b));
      }
    }
  });

  for (final b in Brightness.values) {
    for (final e in kThemeColors.entries) {
      test('${e.key} ${b.name}: surface and ink are fixed, tint and tonal text stay readable', () {
        final cs = keihiScheme(e.value, b);
        final brand = keihiTheme(e.value, b).extension<BrandColors>()!;
        final light = b == Brightness.light;
        expect(cs.surface, light ? KeihiColors.surface : KeihiColors.surfaceDark);
        expect(cs.onSurface, light ? KeihiColors.ink : KeihiColors.cream);
        expect(brand.tint, cs.secondaryContainer);
        expect(contrastRatio(brand.onTint, brand.tint), greaterThanOrEqualTo(kTextContrast));
        expect(contrastRatio(cs.onTertiaryContainer, cs.tertiaryContainer), greaterThanOrEqualTo(kTextContrast));
        expect(contrastRatio(brand.onFill, brand.fill), greaterThanOrEqualTo(kTextContrast));
        // Accent-coloured text (primary) is never too light on the surface.
        expect(contrastRatio(cs.primary, cs.surface), greaterThanOrEqualTo(kTextContrast));
      });
    }
  }
}
