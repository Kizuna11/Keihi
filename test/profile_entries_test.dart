// Tests for Profile's quick row: Learned stores and Tax relief only (Privacy and the intro are rows under Account).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/profile/profile_sections.dart';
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
}
