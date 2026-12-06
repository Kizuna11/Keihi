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

  testWidgets('the three labels share one baseline and the Scan circle never covers its label', (t) async {
    for (final scale in [1.0, 2.0]) {
      final picked = <int>[];
      await t.pumpWidget(_wrap(0, picked.add, scale: scale));
      final bottoms = [for (final l in ['Ledger', 'Scan', 'Profile']) t.getRect(find.text(l)).bottom];
      expect(bottoms.toSet(), hasLength(1), reason: 'at text scale $scale');
      final circle = t.getRect(find.ancestor(of: find.byIcon(Icons.document_scanner), matching: find.byType(AnimatedContainer)));
      expect(circle.bottom, lessThanOrEqualTo(t.getRect(find.text('Scan')).top), reason: 'at text scale $scale');
      // The label under the circle opens Scan too.
      await t.tap(find.text('Scan'));
      expect(picked, [1]);
    }
  });

  test('navBottomInset: nav height, the system inset (at least the 16 dp margin) and a 16 dp gap', () {
    expect(FloatingNav.bottomInsetFor(0), 84 + 16 + 16); // no gesture bar: the nav keeps a 16 dp margin
    expect(FloatingNav.bottomInsetFor(48), 84 + 48 + 16);
    expect(FloatingNav.bottomInsetFor(48) - FloatingNav.heightFor(48), FloatingNav.gap);
  });

  testWidgets('a long tab page padded with navBottomInset scrolls its last item clear of the nav', (t) async {
    const system = EdgeInsets.only(bottom: 48); // a gesture bar
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800), padding: system, viewPadding: system),
        child: Scaffold(
          extendBody: true,
          // Like the tabs: a page with its own Scaffold and app bar inside the shell.
          body: Scaffold(
            appBar: AppBar(title: const Text('Page')),
            body: Builder(
              builder: (c) => ListView(padding: EdgeInsets.only(bottom: navBottomInset(c)), children: [
                for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('Row $i')),
              ]),
            ),
          ),
          bottomNavigationBar: FloatingNav(selectedIndex: 0, onSelected: (_) {}),
        ),
      ),
    ));
    await t.drag(find.byType(ListView), const Offset(0, -5000));
    await t.pumpAndSettle();
    final last = t.getRect(find.ancestor(of: find.text('Row 29'), matching: find.byType(SizedBox)).first);
    final nav = t.getRect(find.byType(FloatingNav));
    expect(nav.height, FloatingNav.heightFor(48));
    expect(last.bottom, lessThanOrEqualTo(nav.top - FloatingNav.gap)); // ends a gap above the nav, raised button included
  });
}
