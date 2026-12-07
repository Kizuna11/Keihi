// Quality checks for the Profile and Settings pass: every UI style, accent and mode at Extra large text on top of the
// phone's largest font, "reduce animations", and contrast of the new texts and icons.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/memory/store_memory.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/profile/profile_page.dart';
import 'package:keihi/screens/profile/settings_page.dart';
import 'package:keihi/theme/appearance.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';
import 'package:keihi/widgets/quick_actions.dart';
import 'package:keihi/widgets/sun_moon_toggle.dart';

double _lum(Color c) => c.computeLuminance();
double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

final _now = DateTime.now();
final _txns = [
  Txn(store: 'MPH', amount: 812.4, date: _now, category: 'Shopping', items: const [
    TxnItem(name: 'Novel', price: 45.9, relief: 'Lifestyle'),
  ]),
];
const _stores = [StoreMemory(key: 'k', from: 'KEDAI RUNCIT AMAN SDN BHD', category: 'Food', scans: 3)];

/// The phone's largest font (2.0) times Keihi's Extra large.
final _extraLarge = KeihiTextScaler(const TextScaler.linear(2), TextSize.extraLarge.factor);

Widget _app(Widget home, Color accent, Brightness b, {bool reduce = false, TextScaler? scaler}) => MaterialApp(
      theme: keihiTheme(accent, b),
      home: MediaQuery(
        data: MediaQueryData(
            size: const Size(360, 780), disableAnimations: reduce, textScaler: scaler ?? TextScaler.noScaling),
        child: home,
      ),
    );

void main() {
  tearDown(() => Radii.style = UiStyle.rounded);

  for (final style in UiStyle.values) {
    testWidgets('${style.label}: Profile, Settings and Ledger pieces at Extra large on the largest phone font, '
        'every accent, light and dark', (t) async {
      Radii.style = style;
      for (final accent in kThemeColors.values) {
        for (final b in Brightness.values) {
          await t.pumpWidget(_app(
              Scaffold(
                  body: ProfileView(
                      profile: const {'name': 'Nur Aina binti Abdullah', 'monthlyBudget': 500},
                      txns: _txns,
                      stores: _stores,
                      email: 'nur.aina.abdullah@example.com',
                      onEdit: () {})),
              accent,
              b,
              reduce: true,
              scaler: _extraLarge));
          await t.scrollUntilVisible(find.text('Monthly recap'), 200); // the last row of Profile
          expect(t.takeException(), isNull);

          await t.pumpWidget(_app(
              SettingsView(profile: const {}, txns: _txns, storeCount: 1, email: 'a@b.my', debug: true), accent, b,
              reduce: true, scaler: _extraLarge));
          await t.scrollUntilVisible(find.text('Delete account'), 200, scrollable: find.byType(Scrollable).first);
          expect(t.takeException(), isNull);

          await t.pumpWidget(_app(
              Scaffold(
                body: SingleChildScrollView(
                  child: Column(children: [
                    BudgetCard(st: MonthStats(_txns, monthOf(_now), _now), budget: 500, onSetBudget: () {}, onTap: () {}),
                    QuickActions([for (final (_, icon, label) in ledgerQuickActions) QuickAction(icon, label, () {})]),
                  ]),
                ),
              ),
              accent,
              b,
              reduce: true,
              scaler: _extraLarge));
          expect(t.takeException(), isNull);
        }
      }
    });
  }

  testWidgets('reduce animations: Settings settles at once and the toggle jumps', (t) async {
    await t.pumpWidget(_app(SettingsView(profile: const {}, txns: _txns, storeCount: 0), KeihiColors.yellow,
        Brightness.light, reduce: true));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse, reason: 'no staggered entrance');
    var dark = false;
    await t.pumpWidget(_app(
        StatefulBuilder(
            builder: (c, set) => Scaffold(body: Center(child: SunMoonToggle(dark: dark, onChanged: (v) => set(() => dark = v))))),
        KeihiColors.yellow,
        Brightness.light,
        reduce: true));
    await t.tap(find.byType(SunMoonToggle));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
    expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
  });

  for (final accent in kThemeColors.entries) {
    for (final b in Brightness.values) {
      test('${accent.key} ${b.name}: chip text, accent labels and the toggle are readable', () {
        final cs = keihiTheme(accent.value, b).colorScheme;
        expect(_contrast(cs.onSurface, cs.surfaceContainer), greaterThanOrEqualTo(4.5), reason: 'learned chips');
        expect(_contrast(cs.primary, cs.surface), greaterThanOrEqualTo(4.5), reason: 'colour name beside THEME COLOR');
        expect(_contrast(cs.primary, cs.surfaceContainer), greaterThanOrEqualTo(3), reason: 'relief chip icon');
        expect(_contrast(cs.primary, cs.onPrimary), greaterThanOrEqualTo(3), reason: 'moon on the dark thumb');
        expect(_contrast(cs.onSecondaryContainer, cs.secondaryContainer), greaterThanOrEqualTo(4.5),
            reason: 'selected text size and UI style');
      });
    }
  }
}
