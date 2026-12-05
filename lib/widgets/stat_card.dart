// Small stat tiles (today, last 7 days, daily average...) and the 2x2 grid that holds them.
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../utils/format.dart';

class StatGrid extends StatelessWidget {
  final MonthStats st;
  const StatGrid(this.st, {super.key});

  @override
  Widget build(BuildContext context) {
    final top = st.topDay;
    final mon = shortMonthName(st.month.month);
    // Today and the last 7 days only make sense for the current month; past months show their busiest day.
    final first = st.isCurrent
        ? [
            StatCard(icon: Icons.today, label: 'Today', value: formatMoney(st.today)),
            StatCard(icon: Icons.date_range, label: 'Last 7 days', value: formatMoney(st.week)),
          ]
        : [
            StatCard(
                icon: Icons.local_fire_department,
                label: top == 0 ? 'Highest day' : 'Highest day ($top $mon)',
                value: formatMoney(top == 0 ? 0 : st.daily[top - 1])),
            StatCard(icon: Icons.receipt, label: 'Receipts', value: '${st.count}'),
          ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(children: [
        Row(children: [Expanded(child: first[0]), const SizedBox(width: 12), Expanded(child: first[1])]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: StatCard(icon: Icons.show_chart, label: 'Daily average', value: formatMoney(st.dailyAvg))),
          const SizedBox(width: 12),
          Expanded(
              child: StatCard(
                  icon: Icons.volunteer_activism, label: 'Tax relief items', value: formatMoney(st.relief))),
        ]),
      ]),
    );
  }
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const StatCard({super.key, required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: cs.primary),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }
}
