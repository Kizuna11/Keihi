// Rows of quick-action tiles, and the Ledger's four: Currency (the converter), Add expense, Tax relief and Short test (Export
// when user testing is off).
import 'package:flutter/material.dart';
import '../config/feature_flags.dart';
import '../theme/keihi_theme.dart';
import 'motion.dart';

/// Where the Ledger's quick tiles (and the Ask Keihi bar) go. Not the Scan tab, which is in the navigation.
enum LedgerDestination {
  currency, // the currency converter (the budget is opened from the ring and the budget line on the header)
  addExpense, // the Add expense sheet
  taxRelief, // the Tax relief page
  shortTest, // the short test (user testing)
  export, // the tax relief Year summary with Export PDF: the fourth tile when user testing is off
  askKeihi, // the Ask Keihi chat: the bar on top of the sheet only, never a tile (it would repeat the bar)
}

/// The Ledger's four quick tiles, in order: icon, label and where each goes. The fourth is Short test, or Export when
/// [userTesting] is off, so the row always has four.
List<(LedgerDestination, IconData, String)> ledgerQuickActionsFor({bool userTesting = kUserTestingEnabled}) => [
      (LedgerDestination.currency, Icons.currency_exchange_rounded, 'Currency'),
      (LedgerDestination.addExpense, Icons.add, 'Add expense'),
      (LedgerDestination.taxRelief, Icons.account_balance_rounded, 'Tax relief'),
      userTesting
          ? (LedgerDestination.shortTest, Icons.checklist_rounded, 'Short test')
          : (LedgerDestination.export, Icons.ios_share_outlined, 'Export'),
    ];

/// The tiles in this build.
final ledgerQuickActions = ledgerQuickActionsFor();

class QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const QuickAction(this.icon, this.label, this.onTap);
}

/// Equal-width tiles: an icon on a tinted rounded square with its label below. Each tile is at least 48 dp tall
/// and wide, and its label wraps at large font sizes.
class QuickActions extends StatelessWidget {
  final List<QuickAction> actions;
  const QuickActions(this.actions, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final a in actions)
          Expanded(
            child: Semantics(
              button: true,
              label: a.label,
              excludeSemantics: true,
              child: PressScale(
                child: InkWell(
                  onTap: a.onTap,
                  borderRadius: Radii.small,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.s, horizontal: Space.xs),
                      child: Column(children: [
                        DecoratedBox(
                          decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: Radii.small),
                          child: SizedBox.square(
                              dimension: 48, child: Icon(a.icon, color: cs.onSecondaryContainer)),
                        ),
                        const SizedBox(height: Space.s),
                        Text(a.label, textAlign: TextAlign.center, style: tt.labelMedium?.copyWith(color: cs.onSurface)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
