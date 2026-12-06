// Widget tests for Profile > Appearance: yellow is selected by default, swatches are 48 dp, the check is readable.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/screens/profile/profile_sections.dart';
import 'package:keihi/theme/keihi_theme.dart';

/// The check mark on a colour swatch (the Light / Dark buttons have their own check).
final _swatchCheck = find.descendant(of: find.byType(CircleAvatar), matching: find.byIcon(Icons.check));

Widget _wrap(Map<String, dynamic> profile) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: Scaffold(body: SingleChildScrollView(child: AppearanceSection(profile: profile))),
    );

void main() {
  testWidgets('no colour saved: Yellow is checked, with a dark check mark', (t) async {
    await t.pumpWidget(_wrap({}));
    final check = t.widget<Icon>(_swatchCheck);
    expect(check.color, KeihiColors.charcoal);
  });

  testWidgets('a dark colour gets a white check mark', (t) async {
    await t.pumpWidget(_wrap({'themeColor': 'Indigo'}));
    expect(t.widget<Icon>(_swatchCheck).color, Colors.white);
  });

  testWidgets('every swatch is at least 48 dp', (t) async {
    await t.pumpWidget(_wrap({}));
    final swatches = find.ancestor(of: find.byType(CircleAvatar), matching: find.byType(InkWell));
    expect(swatches, findsNWidgets(kThemeColors.length));
    for (final e in swatches.evaluate()) {
      final size = (e.renderObject! as RenderBox).size;
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });
}
