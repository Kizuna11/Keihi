// Category colour system: every category has a colour in both modes, the fallback is stable, and colours stay muted and away from the accent.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/category_style.dart';
import 'package:keihi/theme/contrast.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/category_style.dart' show CategoryAvatar, CategoryIcon;

void main() {
  final all = [...kCategoryColors.values, ...kFallbackCategoryColors];

  test('every built-in category has its own light and dark colour', () {
    for (final c in kCategories) {
      expect(kCategoryColors.containsKey(c), isTrue, reason: c);
      expect(categoryColor(c), kCategoryColors[c]!.light);
      expect(categoryColor(c, Brightness.dark), kCategoryColors[c]!.dark);
    }
    expect({for (final c in kCategories) categoryColor(c)}.length, kCategories.length, reason: 'all different');
  });

  test('the fallback for a custom category is stable and ignores capitalisation', () {
    for (final name in ['Groceries', 'Pets', 'Kids', 'Bills', 'Something new']) {
      final i = fallbackCategoryIndex(name);
      expect(fallbackCategoryIndex(name), i);
      expect(fallbackCategoryIndex(name.toUpperCase()), i);
      expect(categoryColor(name), kFallbackCategoryColors[i].light);
      expect(categoryColor(name, Brightness.dark), kFallbackCategoryColors[i].dark);
    }
  });

  test('colours are visible on the page and cards in their mode (3:1)', () {
    for (final c in all) {
      for (final bg in const [KeihiColors.surface, Color(0xFFF8F7F3), Color(0xFFE8E5DE)]) {
        expect(contrastRatio(c.light, bg), greaterThanOrEqualTo(3));
      }
      for (final bg in const [KeihiColors.surfaceDark, Color(0xFF232221), KeihiColors.ink]) {
        expect(contrastRatio(c.dark, bg), greaterThanOrEqualTo(3));
      }
    }
  });

  test('colours are muted and not yellow like the accent', () {
    for (final c in all) {
      for (final v in [c.light, c.dark]) {
        final hsl = HSLColor.fromColor(v);
        // The accent yellow is about 0.98; light pastels read as muted below 0.7.
        expect(hsl.saturation, lessThan(0.7), reason: '$v is muted');
        final hue = hsl.hue;
        expect(hue > 38 && hue < 62, isFalse, reason: '$v is not in the accent yellow hue band');
      }
    }
  });

  testWidgets('icons follow the theme brightness and avatars stay out of semantics', (t) async {
    for (final b in Brightness.values) {
      await t.pumpWidget(MaterialApp(
          theme: keihiTheme(KeihiColors.yellow, b),
          home: const Scaffold(body: Column(children: [CategoryIcon('Food'), CategoryAvatar('Transport')]))));
      await t.pumpAndSettle(); // the theme change animates
      final icon = t.widget<Icon>(find.descendant(of: find.byType(CategoryIcon), matching: find.byType(Icon)));
      expect(icon.color, categoryColor('Food', b));
      expect(icon.icon, categoryIcon('Food'));
    }
    final handle = t.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('directions')), findsNothing);
    handle.dispose();
  });
}
