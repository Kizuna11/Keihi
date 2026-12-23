// Tests for the Ledger's quick tiles (Currency, Add expense, Tax relief, Ask Keihi) and Export PDF's place in Settings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/ask/ask_keihi_page.dart';
import 'package:keihi/screens/converter/converter_page.dart';
import 'package:keihi/screens/ledger/ledger_page.dart';
import 'package:keihi/screens/ledger/relief_page.dart';
import 'package:keihi/screens/ledger/year_summary_page.dart';
import 'package:keihi/screens/profile/settings_page.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/quick_actions.dart';
import 'package:keihi/widgets/settings_row.dart';

/// Records the routes pushed, without building them (the pages read Firestore).
class _Pushes extends NavigatorObserver {
  final routes = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => routes.add(route);
}

void main() {
  testWidgets('the tile row shows Currency, Add expense, Tax relief and Ask Keihi, and no Export', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: Scaffold(body: QuickActions([for (final (_, icon, label) in ledgerQuickActions) QuickAction(icon, label, () {})])),
    ));
    final labels = ['Currency', 'Add expense', 'Tax relief', 'Ask Keihi'];
    final xs = [for (final l in labels) t.getCenter(find.text(l)).dx];
    expect(xs, orderedEquals([...xs]..sort()), reason: 'left to right in this order');
    final widths = {for (final l in labels) t.getSize(find.ancestor(of: find.text(l), matching: find.byType(InkWell))).width};
    expect(widths, hasLength(1), reason: 'four tiles of equal width');
    expect(find.text('Export'), findsNothing);
    expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    expect(find.byIcon(Icons.account_balance_rounded), findsOneWidget);
    expect(find.byIcon(Icons.savings_outlined), findsNothing);
    expect(find.byIcon(Icons.ios_share_outlined), findsNothing);
  });

  test('each tile opens its page; Ask Keihi is the same page as the bar', () {
    expect(ledgerPageFor(LedgerDestination.currency, 2026), isA<ConverterPage>());
    expect(ledgerPageFor(LedgerDestination.addExpense, 2026), isNull, reason: 'Add expense is a sheet');
    expect((ledgerPageFor(LedgerDestination.taxRelief, 2026)! as ReliefPage).year, 2026);
    expect(ledgerPageFor(LedgerDestination.askKeihi, 2026), isA<AskKeihiPage>());
  });

  testWidgets('Export is reachable from Settings > Data and privacy: it opens the Year summary', (t) async {
    final pushes = _Pushes();
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      navigatorObservers: [pushes],
      home: const SettingsView(profile: {}, txns: [], storeCount: 0, email: 'a@b.my', debug: false),
    ));
    await t.scrollUntilVisible(find.text('Export tax relief PDF'), 200, scrollable: find.byType(Scrollable).first);
    final row = find.widgetWithText(SettingsRow, 'Export tax relief PDF');
    expect(t.widget<SettingsRow>(row).icon, Icons.ios_share_outlined);
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    pushes.routes.clear();
    await t.tap(row);
    // Not pumped: the pushed page is checked, not built.
    final route = pushes.routes.single as MaterialPageRoute<dynamic>;
    final page = route.builder(t.element(row));
    expect(page, isA<YearSummaryPage>());
    expect((page as YearSummaryPage).year, DateTime.now().year);
  });
}
