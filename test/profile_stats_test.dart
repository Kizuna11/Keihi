// Tests for Profile: the stats helpers (receipts this month, tax relief items this year, month total), the stats row,
// the Light / Dark / System cards and the settings rows.
import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/profile/profile_sections.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/profile_stats.dart';
import 'package:keihi/widgets/settings_row.dart';

final _now = DateTime(2026, 12, 7);
final _txns = [
  Txn(store: 'MPH', amount: 80, date: DateTime(2026, 12, 2), category: 'Shopping', items: const [
    TxnItem(name: 'Novel', price: 45.9, relief: 'Lifestyle'),
    TxnItem(name: 'Snack', price: 4.1),
  ]),
  Txn(store: 'Petronas', amount: 50.5, date: DateTime(2026, 12, 6), category: 'Transport'),
  // Earlier this year: its relief item counts for the year, not for the month.
  Txn(store: 'Decathlon', amount: 1200, date: DateTime(2026, 5, 9), category: 'Shopping', items: const [
    TxnItem(name: 'Racket', price: 850, relief: 'Sports'),
    TxnItem(name: 'Shoes', price: 350, relief: 'Sports'),
  ]),
  // Last year: counts for nothing.
  Txn(store: 'Old', amount: 99, date: DateTime(2025, 12, 20), category: 'Shopping', items: const [
    TxnItem(name: 'Book', price: 99, relief: 'Lifestyle'),
  ]),
];

Widget _wrap(Widget w, {double scale = 1, Brightness b = Brightness.light}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: SingleChildScrollView(child: w)),
      ),
    );

void main() {
  group('stats helpers', () {
    test('receipts this month, tax relief items this year, total tracked this month', () {
      final s = ProfileStats.of(_txns, _now);
      expect(s.receiptsThisMonth, 2);
      expect(s.reliefItemsThisYear, 3);
      expect(s.totalThisMonth, closeTo(130.5, 1e-9));
    });
    test('no transactions: all zero', () {
      final s = ProfileStats.of(const [], _now);
      expect(s.receiptsThisMonth, 0);
      expect(s.reliefItemsThisYear, 0);
      expect(s.totalThisMonth, 0);
    });
    test('a new month starts from zero, the year keeps counting', () {
      final s = ProfileStats.of(_txns, DateTime(2026, 11, 15));
      expect(s.receiptsThisMonth, 0);
      expect(s.reliefItemsThisYear, 3);
    });
  });

  testWidgets('stats row: three labelled values for screen readers', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_wrap(ProfileStatsRow(ProfileStats.of(_txns, _now))));
    expect(find.bySemanticsLabel('Receipts this month: 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Tax relief items this year: 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Tracked this month: RM 130.50'), findsOneWidget);
    handle.dispose();
  });

  for (final b in Brightness.values) {
    testWidgets('largest font size, ${b.name}: stats, appearance and settings rows do not overflow', (t) async {
      await t.pumpWidget(_wrap(
          Column(children: [
            ProfileStatsRow(ProfileStats.of(_txns, _now)),
            const AppearanceSection(profile: {'themeMode': 'dark'}),
            SettingsRow(icon: Icons.logout, title: 'Log out', subtitle: 'someone@example.com', onTap: () {}),
          ]),
          scale: 2,
          b: b));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('appearance: System, Light and Dark cards; the saved mode is selected', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_wrap(const AppearanceSection(profile: {'themeMode': 'dark'})));
    expect(find.byType(ThemeModeCard), findsNWidgets(3));
    expect(t.getSemantics(find.bySemanticsLabel('Dark')).flagsCollection.isSelected, Tristate.isTrue);
    expect(t.getSemantics(find.bySemanticsLabel('Light')).flagsCollection.isSelected, Tristate.isFalse);
    expect(find.bySemanticsLabel('System, use device settings'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('appearance: nothing saved means System', (t) async {
    await t.pumpWidget(_wrap(const AppearanceSection(profile: {})));
    final selected = t.widgetList<ThemeModeCard>(find.byType(ThemeModeCard)).where((c) => c.selected);
    expect(selected.single.mode, ThemeMode.system);
  });

  testWidgets('a theme card is at least 48 dp and reports its tap', (t) async {
    var taps = 0;
    await t.pumpWidget(_wrap(SizedBox(
        width: 110,
        child: ThemeModeCard(mode: ThemeMode.light, accent: KeihiColors.yellow, selected: false, onTap: () => taps++))));
    final size = t.getSize(find.byType(ThemeModeCard));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    await t.tap(find.byType(ThemeModeCard));
    expect(taps, 1);
  });

  testWidgets('settings row: icon tile, title, subtitle and chevron; at least 48 dp tall', (t) async {
    var taps = 0;
    await t.pumpWidget(_wrap(SettingsRow(
        icon: Icons.history, title: 'Learned stores', subtitle: 'From your saved receipts', onTap: () => taps++)));
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(t.getSize(find.byType(ListTile)).height, greaterThanOrEqualTo(48));
    await t.tap(find.text('Learned stores'));
    expect(taps, 1);
  });
}
