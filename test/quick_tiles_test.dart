// Tests for the Ledger's quick tiles (Currency, Add expense, Tax relief, Feedback or Export), Export PDF's place in
// Settings, and the hero's budget line (normal, over budget, no budget).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ask/ask_keihi_page.dart';
import 'package:keihi/screens/converter/converter_page.dart';
import 'package:keihi/screens/ledger/ledger_page.dart';
import 'package:keihi/screens/ledger/relief_page.dart';
import 'package:keihi/screens/ledger/year_summary_page.dart';
import 'package:keihi/screens/profile/settings_page.dart';
import 'package:keihi/screens/testing/quick_feedback_page.dart';
import 'package:keihi/theme/contrast.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';
import 'package:keihi/widgets/quick_actions.dart';
import 'package:keihi/widgets/settings_row.dart';

/// Records the routes pushed, without building them (the pages read Firestore).
class _Pushes extends NavigatorObserver {
  final routes = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => routes.add(route);
}

/// The budget line's two parts (what is left or over, and "/ budget").
List<TextSpan> _spans(WidgetTester t) {
  final text = t.widget<Text>(find.descendant(of: find.byType(BudgetLine), matching: find.byType(Text)));
  return (text.textSpan! as TextSpan).children!.cast<TextSpan>();
}

void main() {
  testWidgets('the tile row shows Currency, Add expense, Tax relief and Feedback; no second Ask Keihi sparkle', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: Scaffold(body: QuickActions([for (final (_, icon, label) in ledgerQuickActions) QuickAction(icon, label, () {})])),
    ));
    final labels = ['Currency', 'Add expense', 'Tax relief', 'Feedback'];
    final xs = [for (final l in labels) t.getCenter(find.text(l)).dx];
    expect(xs, orderedEquals([...xs]..sort()), reason: 'left to right in this order');
    final widths = {for (final l in labels) t.getSize(find.ancestor(of: find.text(l), matching: find.byType(InkWell))).width};
    expect(widths, hasLength(1), reason: 'four tiles of equal width');
    expect(find.text('Ask Keihi'), findsNothing);
    expect(find.text('Export'), findsNothing);
    expect(find.byIcon(Icons.rate_review_rounded), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
    expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
    expect(find.byIcon(Icons.account_balance_rounded), findsOneWidget);
  });

  test('with user testing off, Export takes the fourth slot, so the row still has four', () {
    final off = ledgerQuickActionsFor(userTesting: false);
    expect([for (final a in off) a.$3], ['Currency', 'Add expense', 'Tax relief', 'Export']);
    expect(off.last.$2, Icons.ios_share_outlined);
    expect([for (final a in ledgerQuickActionsFor(userTesting: true)) a.$3].last, 'Feedback');
  });

  test('each tile opens its page; Feedback is Share feedback; the bar still opens Ask Keihi', () {
    expect(ledgerPageFor(LedgerDestination.currency, 2026), isA<ConverterPage>());
    expect(ledgerPageFor(LedgerDestination.addExpense, 2026), isNull, reason: 'Add expense is a sheet');
    expect((ledgerPageFor(LedgerDestination.taxRelief, 2026)! as ReliefPage).year, 2026);
    expect(ledgerPageFor(LedgerDestination.feedback, 2026), isA<QuickFeedbackPage>());
    expect((ledgerPageFor(LedgerDestination.export, 2026)! as YearSummaryPage).year, 2026);
    expect(ledgerPageFor(LedgerDestination.askKeihi, 2026), isA<AskKeihiPage>());
  });

  group('the budget line', () {
    Widget card(double budget, {VoidCallback? onBudget, VoidCallback? onSet, double scale = 1}) => MaterialApp(
          theme: keihiTheme(KeihiColors.yellow, Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: BudgetCard(
                  st: MonthStats([Txn(store: 'A', amount: 390.96, date: DateTime(2026, 12, 2), category: 'Food')],
                      DateTime(2026, 12), DateTime(2026, 12, 8)),
                  budget: budget,
                  onSetBudget: onSet ?? () {},
                  onBudget: onBudget ?? () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        );

    testWidgets('normal: left / budget, in the total\'s column, and it opens Budgets', (t) async {
      var opened = 0;
      await t.pumpWidget(card(500, onBudget: () => opened++));
      await t.pumpAndSettle();
      final line = find.text('RM 109.04 / RM 500.00', findRichText: true);
      expect(line, findsOneWidget);
      expect(find.bySemanticsLabel('RM 109.04 left of RM 500.00 budget'), findsOneWidget);
      expect(t.getTopLeft(line).dx, closeTo(t.getTopLeft(find.text('RM 390.96')).dx, 1), reason: 'same left edge');
      final ring = find.bySemanticsLabel(RegExp('^Budget used'));
      expect(t.getRect(find.byType(BudgetLine)).overlaps(t.getRect(ring)), isFalse, reason: 'clear of the ring');
      expect(t.getSize(find.byType(BudgetLine)).height, greaterThanOrEqualTo(48));
      final spans = _spans(t);
      expect(spans.first.style!.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(spans.first.style!.color, isNot(spans.last.style!.color), reason: 'the budget part is lighter');
      expect(find.byIcon(Icons.chevron_right), findsWidgets);
      await t.tap(find.byType(BudgetLine));
      expect(opened, 1);
      expect(find.text('81%'), findsNothing);
      expect(find.text('78%'), findsOneWidget, reason: 'the ring is unchanged');
    });

    testWidgets('over budget: the over part in the danger colour', (t) async {
      await t.pumpWidget(card(362.05));
      await t.pumpAndSettle();
      expect(find.text('RM 28.91 over / RM 362.05', findRichText: true), findsOneWidget);
      expect(find.bySemanticsLabel('RM 28.91 over the RM 362.05 budget'), findsOneWidget);
      final over = _spans(t).first;
      final c = t.element(find.byType(BudgetLine));
      expect(over.style!.color, BudgetLine.overTextColor(c));
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(t.widget<Icon>(find.byIcon(Icons.warning_amber_rounded)).color, Theme.of(c).colorScheme.error);
    });

    for (final b in Brightness.values) {
      testWidgets('${b.name}: the over amount reads at 4.5:1 and the warning icon at 3:1 in every accent', (t) async {
        for (final accent in kThemeColors.values) {
          await t.pumpWidget(MaterialApp(theme: keihiTheme(accent, b), home: const SizedBox()));
          final c = t.element(find.byType(SizedBox));
          final hero = c.brand.hero;
          expect(minContrast(BudgetLine.overTextColor(c), hero), greaterThanOrEqualTo(kTextContrast));
          expect(minContrast(Theme.of(c).colorScheme.error, hero), greaterThanOrEqualTo(3));
          if (minContrast(Theme.of(c).colorScheme.error, hero) >= kTextContrast) {
            expect(BudgetLine.overTextColor(c), Theme.of(c).colorScheme.error, reason: 'the danger colour where it reads');
          }
        }
      });
    }

    testWidgets('no budget: "Set a budget" with the chevron opens the budget field', (t) async {
      var set = 0;
      await t.pumpWidget(card(0, onSet: () => set++));
      await t.pumpAndSettle();
      expect(find.text('Set a budget'), findsOneWidget);
      expect(find.descendant(of: find.byType(BudgetLine), matching: find.byIcon(Icons.chevron_right)), findsOneWidget);
      await t.tap(find.text('Set a budget'));
      expect(set, 1);
    });

    testWidgets('small phone, largest text: no overflow in any state', (t) async {
      for (final b in [500.0, 362.05, 0.0]) {
        await t.pumpWidget(card(b, scale: 2));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'budget $b');
      }
    });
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
