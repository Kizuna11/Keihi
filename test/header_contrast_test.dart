// Header contrast: every text on the Ledger's gradient header reaches 4.5:1 on both ends of the gradient, in every accent and mode.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/contrast.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  test('minContrast takes the worst background and blends a translucent colour first', () {
    const bgs = [Colors.white, Color(0xFF777777)];
    expect(minContrast(Colors.black, bgs), closeTo(contrastRatio(Colors.black, const Color(0xFF777777)), 1e-9));
    expect(minContrast(Colors.black.withValues(alpha: 0.5), const [Colors.white]),
        lessThan(contrastRatio(Colors.black, Colors.white)));
  });

  test('readableOn keeps a colour that passes and swaps one that does not', () {
    expect(readableOn(const [KeihiColors.yellow], KeihiColors.ink), KeihiColors.ink);
    expect(readableOn(const [KeihiColors.yellow], Colors.white), KeihiColors.ink, reason: 'white on yellow is 1.6:1');
    expect(readableOn(const [KeihiColors.surfaceDark], const Color(0xFF333333)), KeihiColors.cream);
  });

  test('mutedOn raises the opacity until the text reaches 4.5:1', () {
    const bgs = [KeihiColors.yellowLight, KeihiColors.yellowDeep];
    final faint = KeihiColors.ink.withValues(alpha: 0.6);
    expect(minContrast(faint, bgs), lessThan(kTextContrast), reason: 'the starting point is too light');
    final m = mutedOn(bgs, KeihiColors.ink, alpha: 0.6);
    expect(minContrast(m, bgs), greaterThanOrEqualTo(kTextContrast));
    expect(m.a, greaterThan(0.6));
  });

  for (final b in Brightness.values) {
    for (final e in kThemeColors.entries) {
      test('${e.key} ${b.name}: header text, secondary text and the total reach 4.5:1 on the gradient', () {
        final brand = keihiTheme(e.value, b).extension<BrandColors>()!;
        for (final (name, c) in [('text', brand.onHero), ('secondary', brand.onHeroMuted), ('total', brand.heroNumber)]) {
          expect(minContrast(c, brand.hero), greaterThanOrEqualTo(kTextContrast), reason: name);
        }
      });
    }
  }
}
