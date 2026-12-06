// Bar chart of spending per day for one month (ledger dashboard).
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import '../models/month_stats.dart';
import '../utils/format.dart';
import 'section_card.dart';

class DailyChart extends StatelessWidget {
  final MonthStats st;
  const DailyChart(this.st, {super.key});

  static String _compact(double v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final daily = st.daily;
    final month = st.month;
    final highlight = st.isCurrent ? DateTime.now().day : st.topDay;
    final maxY = math.max(10.0, daily.reduce(math.max) * 1.2);
    final label = money(Theme.of(context).textTheme.labelSmall)!.copyWith(color: cs.onSurfaceVariant);
    return SectionCard(
      title: 'Daily spending in ${monthLabel(month)}',
      child: SizedBox(
        height: 200,
        child: BarChart(BarChartData(
          maxY: maxY,
          alignment: BarChartAlignment.spaceBetween,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(color: cs.outlineVariant, strokeWidth: 0.5)),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : SideTitleWidget(meta: meta, child: Text(_compact(v), style: label)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, meta) {
                  final d = v.toInt();
                  final show = d == 1 || d % 5 == 0;
                  return SideTitleWidget(meta: meta, child: Text(show ? '$d' : '', style: label));
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => cs.inverseSurface,
              getTooltipItem: (g, _, rod, _) => BarTooltipItem(
                  '${g.x} ${shortMonthName(month.month)}\n${formatMoney(rod.toY)}',
                  money(Theme.of(context).textTheme.labelMedium)!.copyWith(color: cs.onInverseSurface)),
            ),
          ),
          barGroups: [
            for (var i = 0; i < daily.length; i++)
              BarChartGroupData(x: i + 1, barRods: [
                BarChartRodData(
                  toY: daily[i],
                  width: 6,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Space.xs)),
                  color: i + 1 == highlight ? cs.primary : cs.primary.withValues(alpha: 0.45),
                ),
              ]),
          ],
        )),
      ),
    );
  }
}
