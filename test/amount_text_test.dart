// Number styling: AmountText uses tabular figures and a heavier weight than labels; the count-up keeps the same styling.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/amount_text.dart';
import 'package:keihi/widgets/count_up.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: MediaQuery(data: MediaQueryData(disableAnimations: reduce), child: Scaffold(body: Center(child: child))),
    );

void main() {
  test('styleOf: tabular figures, at least w700, a heavier style keeps its weight', () {
    final s = AmountText.styleOf(const TextStyle(fontSize: 14, fontWeight: FontWeight.w500));
    expect(s.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(s.fontWeight, FontWeight.w700);
    expect(s.fontSize, 14);
    expect(AmountText.styleOf(const TextStyle(fontWeight: FontWeight.w800)).fontWeight, FontWeight.w800);
    expect(AmountText.styleOf(null, weight: FontWeight.w500).fontWeight, FontWeight.w500);
  });

  testWidgets('shows the amount with the RM helper, in tabular figures', (t) async {
    await t.pumpWidget(_app(const AmountText(1234.5)));
    expect(find.text('RM 1234.50'), findsOneWidget);
    final text = t.widget<Text>(find.text('RM 1234.50'));
    expect(text.style!.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(text.style!.fontWeight!.value, greaterThanOrEqualTo(FontWeight.w700.value));
  });

  testWidgets('the count-up uses tabular figures, so its width does not jump between digits', (t) async {
    await t.pumpWidget(_app(const CountUpMoney(888.88)));
    await t.pump(const Duration(milliseconds: 100));
    final text = t.widget<Text>(find.byType(Text));
    expect(text.style!.fontFeatures, contains(const FontFeature.tabularFigures()));
    await t.pumpAndSettle();
    expect(find.text('RM 888.88'), findsOneWidget);
  });

  testWidgets('reduce animations: the count-up shows the final amount at once', (t) async {
    await t.pumpWidget(_app(const CountUpMoney(42), reduce: true));
    await t.pump();
    expect(find.text('RM 42.00'), findsOneWidget);
  });
}
