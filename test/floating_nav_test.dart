// Widget tests for the floating navigation: same three destinations and indexes as the old bottom bar.
import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/floating_nav.dart';

Widget _wrap(int index, ValueChanged<int> onSelected, {double scale = 1, Brightness b = Brightness.light}) =>
    MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
        child: Scaffold(
            extendBody: true,
            body: const SizedBox.expand(),
            bottomNavigationBar: FloatingNav(selectedIndex: index, onSelected: onSelected)),
      ),
    );

void main() {
  testWidgets('Ledger, Scan and Profile select tabs 0, 1 and 2', (t) async {
    final picked = <int>[];
    await t.pumpWidget(_wrap(0, picked.add));
    await t.tap(find.bySemanticsLabel('Ledger'));
    await t.tap(find.bySemanticsLabel('Scan'));
    await t.tap(find.bySemanticsLabel('Profile'));
    expect(picked, [0, 1, 2]);
  });

  testWidgets('the open tab is marked as selected for screen readers', (t) async {
    await t.pumpWidget(_wrap(2, (_) {}));
    expect(t.getSemantics(find.bySemanticsLabel('Profile')).flagsCollection.isSelected, Tristate.isTrue);
    expect(t.getSemantics(find.bySemanticsLabel('Ledger')).flagsCollection.isSelected, Tristate.isFalse);
  });

  testWidgets('largest font size, dark mode: no overflow', (t) async {
    await t.pumpWidget(_wrap(1, (_) {}, scale: 2, b: Brightness.dark));
    expect(t.takeException(), isNull);
  });

  testWidgets('pages get bottom padding for the nav, so the last item can scroll clear of it', (t) async {
    late double bottom;
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: Scaffold(
          extendBody: true,
          body: Builder(builder: (c) {
            bottom = MediaQuery.paddingOf(c).bottom;
            return const SizedBox.expand();
          }),
          bottomNavigationBar: FloatingNav(selectedIndex: 0, onSelected: (_) {})),
    ));
    expect(bottom, greaterThanOrEqualTo(64 + 20)); // pill plus the raised Scan button
  });
}
