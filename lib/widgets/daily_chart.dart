// Bar chart of spending per day for one month (ledger dashboard): rounded accent bars, today highlighted, tap a bar to see its amount, and a text summary.
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'section_card.dart';

/// The chart in words, under it (and for screen readers): the highest day, the daily average and how many days had
/// spending, or "No spending in (month) yet." when there is none.
String dailySummary(MonthStats st, DateTime now) {
  if (st.total <= 0) return 'No spending in ${monthLabel(st.month)} yet.';
  final top = st.topDay;
  final days = st.isCurrent ? now.day : st.daily.length;
  final spent = st.daily.take(days).where((d) => d > 0).length;
  return 'Highest: $top ${shortMonthName(st.month.month)}, ${formatMoney(st.daily[top - 1])}. '
      'Average ${formatMoney(st.dailyAvg)} a day. '
      'Spent on $spent of $days days${st.isCurrent ? ' so far' : ''}.';
}

class DailyChart extends StatefulWidget {
  final MonthStats st;
  const DailyChart(this.st, {super.key});

  @override
  State<DailyChart> createState() => _DailyChartState();
}

class _DailyChartState extends State<DailyChart> {
  int? _selected; // the day whose amount is shown, after a tap

  static String _compact(double v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);

  @override
  void didUpdateWidget(DailyChart old) {
    super.didUpdateWidget(old);
    if (old.st.month != widget.st.month) _selected = null; // another month: start fresh
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brand = context.brand;
    final st = widget.st;
    final daily = st.daily;
    final month = st.month;
    // Today in the current month; the busiest day in a past month.
    final highlight = st.isCurrent ? DateTime.now().day : st.topDay;
    final maxY = math.max(10.0, daily.reduce(math.max) * 1.2);
    final label = money(Theme.of(context).textTheme.labelSmall)!.copyWith(color: cs.onSurfaceVariant);
    // Accent bars with a soft gradient (lighter at the foot), so the highlighted day (solid) stands out; a hairline
    // keeps light bars visible on the light card.
    final barGradient = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [Color.lerp(brand.fill, cs.surface, 0.6)!, Color.lerp(brand.fill, cs.surface, 0.2)!],
    );
    final hot = LinearGradient(
        begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color.lerp(cs.primary, cs.surface, 0.25)!, cs.primary]);
    final selected = _selected;
    // A touch narrower in a 29 to 31 day month; fully rounded tops.
    final barWidth = daily.length > 28 ? 6.0 : 7.0;
    final summary = Text(dailySummary(st, DateTime.now()),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant));
    if (st.total <= 0) {
      return SectionCard(title: 'Daily spending in ${monthLabel(month)}', child: summary);
    }
    return SectionCard(
      title: 'Daily spending in ${monthLabel(month)}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          label: highlight == 0
              ? null
              : '${st.isCurrent ? 'Today' : 'Highest day'}, $highlight ${shortMonthName(month.month)}: '
                  '${formatMoney(daily[highlight - 1])}',
          child: SizedBox(
            height: 200,
            child: BarChart(BarChartData(
              maxY: maxY,
              alignment: BarChartAlignment.spaceBetween,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                  drawVerticalLine: false,
                  // Light dashed grid lines: there to read heights against, not to look at.
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: cs.outlineVariant.withValues(alpha: 0.6), strokeWidth: 0.5, dashArray: const [3, 3])),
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
                      final show = d == 1 || d % 5 == 0 || d == highlight;
                      return SideTitleWidget(
                          meta: meta,
                          child: Text(show ? '$d' : '',
                              style: d == highlight ? label.copyWith(color: cs.onSurface, fontWeight: FontWeight.w800) : label));
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                // A tap keeps the bar's amount showing (tap it again to hide it), instead of only while pressed.
                handleBuiltInTouches: false,
                touchCallback: (event, response) {
                  if (event is! FlTapUpEvent) return;
                  final day = response?.spot?.touchedBarGroup.x;
                  setState(() => _selected = day == null || day == _selected ? null : day);
                },
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => cs.inverseSurface,
                  tooltipBorderRadius: Radii.small,
                  tooltipMargin: Space.s,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItem: (g, _, rod, _) => BarTooltipItem(
                      '${g.x} ${shortMonthName(month.month)}\n${formatMoney(rod.toY)}',
                      money(Theme.of(context).textTheme.labelMedium)!.copyWith(color: cs.onInverseSurface)),
                ),
              ),
              barGroups: [
                for (var i = 0; i < daily.length; i++)
                  BarChartGroupData(
                    x: i + 1,
                    showingTooltipIndicators: i + 1 == selected ? const [0] : const [],
                    barRods: [
                      BarChartRodData(
                        toY: daily[i],
                        width: barWidth,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(barWidth / 2)),
                        gradient: i + 1 == highlight || i + 1 == selected ? hot : barGradient,
                        borderSide: daily[i] > 0 && i + 1 != highlight
                            ? BorderSide(color: cs.primary.withValues(alpha: 0.4), width: 0.5)
                            : const BorderSide(width: 0, color: Colors.transparent),
                      ),
                    ],
                  ),
              ],
            )),
          ),
        ),
        if (highlight > 0) ...[
          const SizedBox(height: Space.s),
          Wrap(spacing: Space.m, runSpacing: Space.xs, alignment: WrapAlignment.spaceBetween, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: Space.s),
              Text(st.isCurrent ? 'Today' : 'Highest day', style: label),
            ]),
            Text('Tap a bar to see its amount', style: label),
          ]),
        ],
        const SizedBox(height: Space.s),
        summary,
      ]),
    );
  }
}
