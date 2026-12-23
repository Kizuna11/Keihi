// Rows of quick-action tiles, and the Ledger's four: Currency (the converter), Add expense, Tax relief and Ask Keihi.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'motion.dart';

/// Where the Ledger's quick tiles go. Four different places, and not the Scan tab, which is in the navigation.
enum LedgerDestination {
  currency, // the currency converter (the budget is opened from the ring and Budget line on the header)
  addExpense, // the Add expense sheet
  taxRelief, // the Tax relief page
  askKeihi, // the Ask Keihi chat, the same page as the Ask Keihi bar (Export PDF is in Tax relief > Year summary and Settings)
}

/// The Ledger's quick tiles, in order: icon, label and where each goes.
const ledgerQuickActions = [
  (LedgerDestination.currency, Icons.currency_exchange_rounded, 'Currency'),
  (LedgerDestination.addExpense, Icons.add, 'Add expense'),
  (LedgerDestination.taxRelief, Icons.account_balance_rounded, 'Tax relief'),
  (LedgerDestination.askKeihi, Icons.auto_awesome_rounded, 'Ask Keihi'),
];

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
