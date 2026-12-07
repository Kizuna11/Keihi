// Small stat tiles (today, last 7 days, daily average...) and the 2x2 grid that holds them.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import '../models/month_stats.dart';
import '../utils/format.dart';
import 'amount_text.dart';
import 'trend_chip.dart';

class StatGrid extends StatelessWidget {
  final MonthStats st;

  /// Daily totals of the last 14 days, drawn as a sparkline in the Daily average card (none when null or all zero).
  final List<double>? spark;
  const StatGrid(this.st, {super.key, this.spark});

  @override
  Widget build(BuildContext context) {
    final top = st.topDay;
    final mon = shortMonthName(st.month.month);
    // Today and the last 7 days only make sense for the current month; past months show their busiest day.
    final first = st.isCurrent
        ? [
            StatCard(icon: Icons.wb_sunny_outlined, label: 'Today', value: formatMoney(st.today)),
            StatCard(icon: Icons.date_range_outlined, label: 'Last 7 days', value: formatMoney(st.week)),
          ]
        : [
            StatCard(
                icon: Icons.local_fire_department,
                label: top == 0 ? 'Highest day' : 'Highest day ($top $mon)',
                value: formatMoney(top == 0 ? 0 : st.daily[top - 1])),
            StatCard(icon: Icons.receipt, label: 'Receipts', value: '${st.count}'),
          ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
      child: Column(children: [
        Row(children: [Expanded(child: first[0]), const SizedBox(width: Space.s), Expanded(child: first[1])]),
        const SizedBox(height: Space.s),
        Row(children: [
          Expanded(
              child: StatCard(
                  icon: Icons.show_chart,
                  label: 'Daily average',
                  value: formatMoney(st.dailyAvg),
                  footer: spark != null && spark!.any((v) => v > 0) ? Sparkline(spark!) : null)),
          const SizedBox(width: Space.s),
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
  final Widget? footer; // e.g. a sparkline under the value
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.footer});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: Radii.medium),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Tonal: an INK icon on the accent tint (a solid accent fill is only for a screen's main action).
        ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(color: context.brand.tint, borderRadius: Radii.small),
            child: SizedBox.square(dimension: 32, child: Icon(icon, size: 18, color: context.brand.onTint)),
          ),
        ),
        const SizedBox(height: Space.s),
        Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: Space.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: AmountText.styleOf(Theme.of(context).textTheme.titleLarge)),
        ),
        if (footer case final f?) ...[const SizedBox(height: Space.xs), f],
      ]),
    );
  }
}
