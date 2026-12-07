// The Ledger's compact header: once the big total scrolls away, a slim bar with the month total and a small budget ring stays at the top.
import 'package:flutter/material.dart';
import '../models/budget_status.dart';
import '../models/month_stats.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'amount_text.dart';
import 'budget_card.dart';

/// Shown when [visible] (sliding down from the top), hidden and out of the way otherwise. The numbers are the same
/// MonthStats as the big header. Tapping it scrolls back to the top ([onTap]).
class CompactTotalBar extends StatelessWidget {
  final MonthStats st;
  final double budget;
  final bool visible;
  final VoidCallback onTap;
  const CompactTotalBar({super.key, required this.st, required this.budget, required this.visible, required this.onTap});

  static const height = 56.0;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : Motion.medium;
    final pct = BudgetRing.percent(st.total, budget);
    final status = BudgetStatus.of(st.total, budget);
    final label = st.isCurrent ? 'This month' : monthLabel(st.month);
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, -1),
          duration: duration,
          curve: Motion.curve,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: duration,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft, end: Alignment.bottomRight),
                boxShadow: Shadows.subtle(Theme.of(context).brightness),
              ),
              child: SafeArea(
                bottom: false,
                child: Semantics(
                  button: true,
                  label: '$label: ${formatMoney(st.total)} spent'
                      '${budget > 0 ? '. Budget used: $pct%. ${status.label}' : ''}. Back to the top',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onTap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: height),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                        child: Row(children: [
                          Expanded(
                            child: Text(label,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(color: brand.onHeroMuted)),
                          ),
                          const SizedBox(width: Space.s),
                          Flexible(
                            flex: 2,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: AmountText(st.total, style: tt.titleLarge?.copyWith(color: brand.heroNumber)),
                            ),
                          ),
                          if (budget > 0) ...[
                            const SizedBox(width: Space.m),
                            SizedBox.square(
                              dimension: 28,
                              child: CircularProgressIndicator(
                                value: (st.total / budget).clamp(0, 1).toDouble(),
                                strokeWidth: 4,
                                strokeCap: StrokeCap.round,
                                backgroundColor: brand.onHero.withValues(alpha: 0.18),
                                color: status.color(context, normal: brand.heroNumber),
                              ),
                            ),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
