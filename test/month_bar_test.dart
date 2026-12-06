// Tests for the month bar's arrows: they light up only while pressed, so no grey circle stays after a tap.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/month_bar.dart';

void main() {
  for (final fg in [null, KeihiColors.charcoal]) {
    testWidgets('arrows: a highlight while pressed only, none for hover or focus (foreground $fg)', (t) async {
      DateTime? month = DateTime(2026, 6);
      await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
              builder: (c, setState) =>
                  MonthBar(month: month, foreground: fg, onChanged: (m) => setState(() => month = m))),
        ),
      ));
      final arrow = t.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
      final overlay = arrow.style!.overlayColor!;
      expect(overlay.resolve({WidgetState.pressed}), isNot(Colors.transparent));
      expect(overlay.resolve({WidgetState.hovered}), Colors.transparent);
      expect(overlay.resolve({WidgetState.focused}), Colors.transparent);
      await t.tap(find.byTooltip('Previous month'));
      await t.pumpAndSettle();
      expect(month, DateTime(2026, 5));
    });
  }
}
