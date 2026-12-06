// The Ledger's row of quick-action tiles: Scan, Add expense, Tax relief and All transactions (existing screens).
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'motion.dart';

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
                          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: Radii.small),
                          child: SizedBox.square(
                              dimension: 48, child: Icon(a.icon, color: cs.onPrimaryContainer)),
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
