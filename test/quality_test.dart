// Quality checks for the delight pass: readable colours for every accent, nothing moving with reduced motion,
// and no overflow at the largest font size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/onboarding/intro_page.dart';
import 'package:keihi/screens/scan/scan_page.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';
import 'package:keihi/widgets/mascot.dart';
import 'package:keihi/widgets/morph_button.dart';
import 'package:keihi/widgets/motion.dart';
import 'package:keihi/widgets/quick_actions.dart';
import 'package:keihi/widgets/skeleton.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

final _st = MonthStats([Txn(store: 'A', amount: 812.4, date: DateTime(2026, 12, 2), category: 'Food')],
    DateTime(2026, 12), DateTime(2026, 12, 7));

/// The new pieces of the delight pass on one scrolling page.
Widget _everything(Color accent, Brightness b, {bool reduceMotion = false, double scale = 1}) => MaterialApp(
      theme: keihiTheme(accent, b),
      home: MediaQuery(
        data: MediaQueryData(
            size: const Size(360, 800), disableAnimations: reduceMotion, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              for (final e in MascotExpression.values) Mascot(size: 40, expression: e, blink: true),
              BudgetCard(st: _st, budget: 500, onSetBudget: () {}, onTap: () {}), // over budget
              QuickActions([
                for (final l in ['Budget', 'Add expense', 'Tax relief', 'All transactions'])
                  QuickAction(Icons.circle, l, () {}),
              ]),
              BigScanButton(title: 'Scan receipt', subtitle: 'Finds the edges', onTap: () {}),
              const MorphButton(state: MorphState.done, label: 'Log in', onPressed: null), // a busy spinner always spins
              StaggerScope(
                  child: Column(children: [for (var i = 0; i < 3; i++) Stagger(index: i, child: Text('row $i'))])),
              const SizedBox(height: 300, child: LedgerSkeleton()),
            ]),
          ),
        ),
      ),
    );

void main() {
  for (final accent in kThemeColors.entries) {
    for (final b in Brightness.values) {
      test('${accent.key} ${b.name}: quick tiles, settings icons and the budget ring are readable', () {
        final theme = keihiTheme(accent.value, b);
        final cs = theme.colorScheme;
        final brand = theme.extension<BrandColors>()!;
        expect(_contrast(cs.onPrimaryContainer, cs.primaryContainer), greaterThanOrEqualTo(4.5),
            reason: 'quick tile and settings icons');
        expect(_contrast(cs.onErrorContainer, cs.errorContainer), greaterThanOrEqualTo(4.5), reason: 'delete icon');
        expect(_contrast(cs.onSurfaceVariant, cs.surfaceContainerLow), greaterThanOrEqualTo(4.5),
            reason: 'stat labels');
        for (final h in brand.hero) {
          expect(_contrast(cs.error, h), greaterThanOrEqualTo(3), reason: 'budget ring when over budget');
        }
        expect(_contrast(cs.primary, cs.surface), greaterThanOrEqualTo(3), reason: 'selected theme card border');
      });

      testWidgets('${accent.key} ${b.name}, largest font size: the new pieces do not overflow', (t) async {
        await t.pumpWidget(_everything(accent.value, b, reduceMotion: true, scale: 2));
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('with "reduce animations" on, nothing keeps moving', (t) async {
    await t.pumpWidget(_everything(KeihiColors.yellow, Brightness.light, reduceMotion: true));
    await t.pumpAndSettle(); // times out if anything loops: blinks, reading eyes, halo, pulse
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('with animations on, the decorative loops run (and stop when the page goes)', (t) async {
    await t.pumpWidget(_everything(KeihiColors.yellow, Brightness.light));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpWidget(const SizedBox());
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('first-run intro with every accent: no overflow at the largest font size', (t) async {
    for (final accent in kThemeColors.values) {
      await t.pumpWidget(MaterialApp(
          theme: keihiTheme(accent, Brightness.dark),
          home: MediaQuery(
              data: const MediaQueryData(size: Size(360, 640), disableAnimations: true, textScaler: TextScaler.linear(2)),
              child: IntroPage(onDone: () {}))));
      expect(t.takeException(), isNull);
    }
  });
}
