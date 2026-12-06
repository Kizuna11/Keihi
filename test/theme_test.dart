// Design token checks: every accent colour, light and dark, keeps readable text (WCAG contrast).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/keihi_theme.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

void main() {
  test('yellow is the default accent and comes first', () {
    expect(kThemeColors.keys.first, kDefaultThemeColor);
    expect(kThemeColors[kDefaultThemeColor], KeihiColors.yellow);
  });

  for (final accent in kThemeColors.entries) {
    for (final b in Brightness.values) {
      test('${accent.key} ${b.name}: text and buttons are readable', () {
        final theme = keihiTheme(accent.value, b);
        final cs = theme.colorScheme;
        final brand = theme.extension<BrandColors>()!;
        expect(_contrast(cs.onSurface, cs.surface), greaterThanOrEqualTo(4.5), reason: 'body text');
        expect(_contrast(cs.onSurfaceVariant, cs.surfaceContainerHighest), greaterThanOrEqualTo(4.5),
            reason: 'muted text on the darkest container');
        expect(_contrast(cs.primary, cs.surface), greaterThanOrEqualTo(4.5), reason: 'accent text');
        expect(_contrast(brand.onFill, brand.fill), greaterThanOrEqualTo(4.5), reason: 'main button');
        for (final h in brand.hero) {
          expect(_contrast(brand.onHero, h), greaterThanOrEqualTo(4.5), reason: 'hero text');
          expect(_contrast(brand.heroNumber, h), greaterThanOrEqualTo(3), reason: 'hero total (large text)');
        }
        expect(_contrast(cs.onSecondaryContainer, cs.secondaryContainer), greaterThanOrEqualTo(4.5),
            reason: 'selected chip');
      });
    }
  }

  test('the yellow accent keeps the brand colours', () {
    final light = keihiTheme(KeihiColors.yellow, Brightness.light).extension<BrandColors>()!;
    expect(light.fill, KeihiColors.yellow);
    expect(light.onFill, KeihiColors.charcoal);
    expect(light.hero, [KeihiColors.yellowLight, KeihiColors.yellowDeep]);
    final dark = keihiTheme(KeihiColors.yellow, Brightness.dark);
    expect(dark.colorScheme.surfaceContainerHighest, KeihiColors.charcoal);
    expect(dark.extension<BrandColors>()!.heroNumber, KeihiColors.yellow);
  });
}
