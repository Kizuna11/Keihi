// The month's total spent (counting up) and a ring for the monthly budget, shown in the Ledger's header (on the brand gradient).
import 'package:flutter/material.dart';
import '../models/budget_status.dart';
import '../models/month_stats.dart';
import '../models/month_trend.dart';
import '../theme/contrast.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'amount_text.dart';
import 'coin_pop.dart';
import 'count_up.dart';
import 'trend_chip.dart';

class BudgetCard extends StatelessWidget {
  final MonthStats st;
  final double budget;
  final VoidCallback onSetBudget, onTap;

  /// The ring and the budget line open the budgets screen (the rest of the card opens the transactions).
  final VoidCallback? onBudget;

  /// Against the same days of last month; null hides the chip (nothing last month).
  final MonthTrend? trend;
  const BudgetCard(
      {super.key, required this.st, required this.budget, required this.onSetBudget, required this.onTap, this.trend, this.onBudget});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final brand = context.brand;
    final spent = st.total;
    final onHero = brand.onHero;
    final muted = brand.onHeroMuted; // 4.5:1 on the whole gradient, in every accent
    return InkWell(
      onTap: onTap,
      borderRadius: Radii.medium,
      child: Padding(
        padding: const EdgeInsets.all(Space.s),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(st.isCurrent ? 'Total spent this month' : 'Total spent in ${monthLabel(st.month)}',
                  style: tt.titleSmall?.copyWith(color: muted)),
            ),
            Icon(Icons.chevron_right, color: muted),
          ]),
          const SizedBox(height: Space.xs),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // The most important number on the page: large, counting up, and it shrinks instead of being cut off
                // at big font sizes.
                // The coin from a save lands here (see CoinPop).
                CoinTarget(
                  slot: CoinSlot.total,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: CountUpMoney(spent, style: money(tt.displayMedium)?.copyWith(color: brand.heroNumber)),
                  ),
                ),
                Wrap(spacing: Space.s, runSpacing: Space.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(plural(st.count, 'receipt'), style: tt.bodyMedium?.copyWith(color: muted)),
                  if (trend case final tr?) TrendChip(tr),
                ]),
                // One line in the same column as the total: left (or over) / budget, or "Set a budget".
                BudgetLine(spent: spent, budget: budget, onTap: budget > 0 ? onBudget : onSetBudget),
              ]),
            ),
            if (budget > 0) ...[
              const SizedBox(width: Space.m),
              _OpensBudgets(
                onTap: onBudget,
                child: BudgetRing(
                    spent: spent,
                    budget: budget,
                    color: BudgetStatus.of(spent, budget).color(context, normal: brand.heroNumber),
                    onHero: onHero),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// "RM 109.04 / RM 500.00 >": what is left (ink, medium weight) and the budget (secondary ink), tabular figures.
/// Over budget: "RM 28.91 over / RM 500.00" with the over part in the danger colour. No budget: "Set a budget >".
/// At least 48 dp tall; the whole line is one button.
class BudgetLine extends StatelessWidget {
  final double spent, budget;
  final VoidCallback? onTap;
  const BudgetLine({super.key, required this.spent, required this.budget, this.onTap});

  /// What a screen reader says.
  static String semanticsOf(double spent, double budget) {
    if (budget <= 0) return 'Set a budget';
    if (spent > budget) return '${formatMoney(spent - budget)} over the ${formatMoney(budget)} budget';
    return '${formatMoney(budget - spent)} left of ${formatMoney(budget)} budget';
  }

  /// The danger colour for the over amount, where it is readable (4.5:1) on the whole gradient; else the hero ink
  /// (the warning icon, drawn in the danger colour, then carries the colour).
  static Color overTextColor(BuildContext context) {
    final brand = context.brand;
    final danger = BudgetStatus.over.color(context, normal: brand.onHero);
    return minContrast(danger, brand.hero) >= kTextContrast ? danger : brand.onHero;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final brand = context.brand;
    final base = AmountText.styleOf(tt.bodyLarge, weight: FontWeight.w500);
    final over = budget > 0 && spent > budget;
    final Widget text = budget <= 0
        ? Text('Set a budget', style: tt.bodyLarge?.copyWith(color: brand.onHero, fontWeight: FontWeight.w500))
        : Text.rich(TextSpan(children: [
            TextSpan(
              text: over ? '${formatMoney(spent - budget)} over' : formatMoney(budget - spent),
              style: base.copyWith(color: over ? overTextColor(context) : brand.onHero),
            ),
            TextSpan(text: ' / ${formatMoney(budget)}', style: base.copyWith(color: brand.onHeroMuted)),
          ]));
    return Semantics(
      container: true, // read on its own, not merged into the card
      button: onTap != null,
      label: semanticsOf(spent, budget),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.small,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (over) ...[
              Icon(Icons.warning_amber_rounded, size: 18, color: BudgetStatus.over.color(context, normal: brand.onHero)),
              const SizedBox(width: Space.xs),
            ],
            Flexible(child: text),
            if (onTap != null) Icon(Icons.chevron_right, size: 18, color: brand.onHeroMuted),
          ]),
        ),
      ),
    );
  }
}

/// How much of the budget is used: a ring that fills as the month goes on, with the percentage inside and a short
/// status below ("On track", "Getting close", "Almost at limit", "Over budget"). [color] is the status colour
/// (BudgetStatus.color); a change of status fades the ring to its new colour.
class BudgetRing extends StatelessWidget {
  final double spent, budget;
  final Color color, onHero;
  const BudgetRing({super.key, required this.spent, required this.budget, required this.color, required this.onHero});

  static const size = 88.0;

  /// The percentage of the budget used, rounded (it can go over 100).
  static int percent(double spent, double budget) => budget <= 0 ? 0 : (spent / budget * 100).round();

  @override
  Widget build(BuildContext context) {
    final fraction = budget <= 0 ? 0.0 : (spent / budget).clamp(0, 1).toDouble();
    final pct = percent(spent, budget);
    final status = BudgetStatus.of(spent, budget);
    final tt = Theme.of(context).textTheme;
    return Semantics(
      label: 'Budget used: $pct%. ${status.label}',
      excludeSemantics: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox.square(
        dimension: size,
        child: StatusColorBuilder(color: color, builder: (context, ringColor) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : CountUpMoney.duration,
          curve: Motion.curve,
          builder: (context, v, _) => Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: 9,
              strokeCap: StrokeCap.round,
              backgroundColor: onHero.withValues(alpha: 0.18),
              color: ringColor,
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.m),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('$pct%', style: money(tt.titleMedium)?.copyWith(color: onHero, fontWeight: FontWeight.w800)),
                    Text('used', style: tt.labelSmall?.copyWith(color: onHero)),
                  ]),
                ),
              ),
            ),
          ]),
        )),
        ),
        const SizedBox(height: Space.xs),
        // The status in words, so colour is never the only cue. INK-based text on the header (see heroText).
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: size + Space.l),
          child: Text(status.label,
              textAlign: TextAlign.center, style: tt.labelMedium?.copyWith(color: onHero, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// A part of the card that opens the budgets screen, read as "Open budgets" after its own label.
class _OpensBudgets extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  const _OpensBudgets({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return Semantics(
      button: true,
      hint: 'Opens budgets',
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.small,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: Space.xs), child: child),
      ),
    );
  }
}
