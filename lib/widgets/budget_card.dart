// The coloured card with the month's total spent and progress against the monthly budget.
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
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
    final spent = st.total;
    final over = budget > 0 && spent > budget;
    final onCard = cs.onPrimary;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.6)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(st.isCurrent ? 'Total spent this month' : 'Total spent in ${monthLabel(st.month)}',
                    style: tt.titleSmall?.copyWith(color: onCard.withValues(alpha: 0.85))),
              ),
              Icon(Icons.chevron_right, color: onCard.withValues(alpha: 0.85)),
            ]),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(formatMoney(spent),
                  style: tt.displaySmall?.copyWith(color: onCard, fontWeight: FontWeight.bold)),
            ),
            Text(plural(st.count, 'receipt'),
                style: tt.bodySmall?.copyWith(color: onCard.withValues(alpha: 0.85))),
            const SizedBox(height: 16),
            if (budget > 0) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 10,
                  value: (spent / budget).clamp(0, 1).toDouble(),
                  backgroundColor: onCard.withValues(alpha: 0.25),
                  color: over ? Colors.redAccent : onCard,
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Text(
                      over ? '${formatMoney(spent - budget)} over budget' : '${formatMoney(budget - spent)} left',
                      style: tt.bodyMedium?.copyWith(color: onCard, fontWeight: FontWeight.w600)),
                ),
                Text('Budget ${formatMoney(budget)}',
                    style: tt.bodySmall?.copyWith(color: onCard.withValues(alpha: 0.85))),
              ]),
            ] else
              OutlinedButton.icon(
                onPressed: onSetBudget,
                style: OutlinedButton.styleFrom(foregroundColor: onCard, side: BorderSide(color: onCard)),
                icon: const Icon(Icons.savings_outlined),
                label: const Text('Set a monthly budget'),
              ),
          ]),
        ),
      ),
    );
  }
}
