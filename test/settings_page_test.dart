// Tests for the Settings screen: its rows and values, no Language or Security rows, the debug-only AI model row,
// the light / dark toggle, 48 dp targets and the largest text size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/profile/settings_page.dart';
import 'package:keihi/services/gemini_service.dart' show kGeminiModels;
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/settings_row.dart';
import 'package:keihi/widgets/sun_moon_toggle.dart';

final _txns = [
  Txn(store: 'MPH', amount: 80, date: DateTime.now(), category: 'Shopping', aiFeedback: 'good', aiSource: 'm1', items: const [
    TxnItem(name: 'Novel', price: 45.9, relief: 'Lifestyle'),
  ]),
  Txn(store: 'Shell', amount: 20, date: DateTime.now(), category: 'Transport', aiFeedback: 'bad', aiSource: 'm1'),
];

Widget _wrap(
        {Map<String, dynamic> profile = const {'themeColor': 'Indigo', 'monthlyBudget': 1500},
        bool debug = false,
        double scale = 1,
        Color accent = KeihiColors.yellow,
        Brightness b = Brightness.light}) =>
    MaterialApp(
      theme: keihiTheme(accent, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
        child: SettingsView(profile: profile, txns: _txns, storeCount: 3, email: 'a@b.my', debug: debug),
      ),
    );

/// Scrolls the list until [text] is built.
Future<void> _reach(WidgetTester t, String text) =>
    t.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);

void main() {
  testWidgets('sections and rows, with the current values as subtitles', (t) async {
    await t.pumpWidget(_wrap());
    await t.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Make Keihi feel like yours.'), findsOneWidget);
    expect(find.text('Light mode'), findsOneWidget);
    expect(find.text('Tap to go dark'), findsOneWidget);
    expect(find.text('Indigo · Default text · Rounded'), findsOneWidget);
    expect(find.text('RM 1500.00 a month · Ringgit (RM)'), findsOneWidget);
    for (final s in ['3 stores remembered', '1 item tagged in ${DateTime.now().year}', '2 rated · 1 correct', 'a@b.my']) {
      await _reach(t, s);
      expect(find.text(s), findsOneWidget);
    }
    // Back to the top: the list is long enough that the first rows are no longer built at the bottom.
    await t.drag(find.byType(Scrollable).first, const Offset(0, 5000));
    await t.pumpAndSettle();
    for (final s in ['Learned stores', 'Tax relief', 'Privacy', 'Show intro again', 'Scan feedback', 'Log out']) {
      await _reach(t, s);
    }
  });

  testWidgets('no Language, Security, Notifications or generic Export data rows (Export PDF is its own row)', (t) async {
    await t.pumpWidget(_wrap(debug: true));
    await t.pumpAndSettle();
    await _reach(t, 'Delete account');
    for (final s in ['Language', 'Security', 'Notifications', 'Export data', 'ALERTS']) {
      expect(find.text(s), findsNothing, reason: s);
    }
  });

  testWidgets('the AI model row shows in debug builds only', (t) async {
    await t.pumpWidget(_wrap());
    await _reach(t, 'Delete account');
    expect(find.text('AI model'), findsNothing);
    expect(find.text(kGeminiModels.first), findsNothing);
    await t.pumpWidget(_wrap(debug: true));
    await _reach(t, 'AI model');
    expect(find.text(kGeminiModels.first), findsOneWidget);
  });

  testWidgets('dark theme: the toggle row says Dark mode / Tap to go light', (t) async {
    await t.pumpWidget(_wrap(b: Brightness.dark));
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('Tap to go light'), findsOneWidget);
    expect(t.widget<SunMoonToggle>(find.byType(SunMoonToggle)).dark, isTrue);
  });

  testWidgets('every row is at least 48 dp tall', (t) async {
    await t.pumpWidget(_wrap());
    await t.pumpAndSettle();
    for (final e in find.byType(SettingsRow).evaluate()) {
      expect((e.renderObject! as RenderBox).size.height, greaterThanOrEqualTo(48));
    }
    expect(t.getSize(find.byType(SunMoonToggle)).height, greaterThanOrEqualTo(48));
  });

  testWidgets('largest text, every accent, light and dark: no overflow', (t) async {
    for (final accent in kThemeColors.values) {
      for (final b in Brightness.values) {
        await t.pumpWidget(_wrap(scale: 2.6, accent: accent, b: b, debug: true));
        await t.pumpAndSettle();
        await _reach(t, 'Delete account');
        expect(t.takeException(), isNull);
      }
    }
  });

  testWidgets('the toggle springs to the other side and back to rest', (t) async {
    var dark = false;
    await t.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (c, set) => Scaffold(body: Center(child: SunMoonToggle(dark: dark, onChanged: (v) => set(() => dark = v)))),
      ),
    ));
    await t.tap(find.byType(SunMoonToggle));
    await t.pumpAndSettle();
    expect(dark, isTrue);
    expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
  });
}
