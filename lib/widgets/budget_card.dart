// The month's total spent and progress against the monthly budget, shown in the Ledger's header (on the brand gradient).
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';

class BudgetCard extends StatelessWidget {
  final MonthStats st;
  final double budget;
  final VoidCallback onSetBudget, onTap;
  const BudgetCard(
      {super.key, required this.st, required this.budget, required this.onSetBudget, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final brand = context.brand;
    final spent = st.total;
    final over = budget > 0 && spent > budget;
    final onHero = brand.onHero;
    final muted = onHero.withValues(alpha: 0.8);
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
          // The most important number on the page: large, and it shrinks instead of being cut off at big font sizes.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatMoney(spent), style: money(tt.displayMedium)?.copyWith(color: brand.heroNumber)),
          ),
          Text(plural(st.count, 'receipt'), style: tt.bodyMedium?.copyWith(color: muted)),
          const SizedBox(height: Space.m),
          if (budget > 0) ...[
            ClipRRect(
              borderRadius: Radii.small,
              child: LinearProgressIndicator(
                minHeight: 10,
                value: (spent / budget).clamp(0, 1).toDouble(),
                backgroundColor: onHero.withValues(alpha: 0.18),
                color: over ? cs.error : brand.heroNumber,
              ),
            ),
            const SizedBox(height: Space.s),
            Wrap(spacing: Space.m, runSpacing: Space.xs, alignment: WrapAlignment.spaceBetween, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (over) ...[Icon(Icons.warning_amber_rounded, size: 18, color: onHero), const SizedBox(width: Space.xs)],
                Flexible(
                  child: Text(over ? '${formatMoney(spent - budget)} over budget' : '${formatMoney(budget - spent)} left',
                      style: money(tt.bodyMedium)?.copyWith(color: onHero, fontWeight: FontWeight.w700)),
                ),
              ]),
              Text('Budget ${formatMoney(budget)}', style: money(tt.bodyMedium)?.copyWith(color: muted)),
            ]),
          ] else
            OutlinedButton.icon(
              onPressed: onSetBudget,
              style: OutlinedButton.styleFrom(foregroundColor: onHero, side: BorderSide(color: onHero)),
              icon: const Icon(Icons.savings_outlined),
              label: const Text('Set a monthly budget'),
            ),
        ]),
      ),
    );
  }
}
