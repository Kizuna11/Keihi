// Donut and legend of spending by category for one month (ledger dashboard), with the month total inside and a text summary.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import '../models/month_stats.dart';
import '../utils/format.dart';
import 'amount_text.dart';
import 'category_style.dart';
import 'section_card.dart';

/// Categories with spending, most first.
List<MapEntry<String, double>> categoriesBySpend(MonthStats st) =>
    st.byCat.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));

/// The donut in words: the biggest category with its share, the next ones, and how many there are.
String categorySummary(MonthStats st) {
  final cats = categoriesBySpend(st);
  if (cats.isEmpty || st.total <= 0) return 'No spending by category yet.';
  int pct(double v) => (v / st.total * 100).round();
  final top = cats.first;
  final next = cats.skip(1).take(2).map((e) => '${e.key} ${pct(e.value)}%').join(', ');
  return '${top.key} is the biggest: ${pct(top.value)}% (${formatMoney(top.value)}).'
      '${next.isEmpty ? '' : ' Then $next.'}'
      ' ${cats.length} ${cats.length == 1 ? 'category' : 'categories'} in all.';
}

class CategoryCard extends StatelessWidget {
  final MonthStats st;
  const CategoryCard(this.st, {super.key});

  static const donut = 132.0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final cats = categoriesBySpend(st);
    final summary = Text(categorySummary(st), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant));
    if (cats.isEmpty) return SectionCard(title: 'By category', child: summary);
    // The legend is what screen readers hear; the donut is a picture of it.
    final chart = ExcludeSemantics(
      child: SizedBox.square(
        dimension: donut,
        child: Stack(alignment: Alignment.center, children: [
          PieChart(PieChartData(sectionsSpace: 2, centerSpaceRadius: 44, startDegreeOffset: -90, sections: [
            for (final e in cats)
              PieChartSectionData(value: e.value, color: categoryColorOf(context, e.key), radius: 18, showTitle: false),
          ])),
          SizedBox(
            width: 76,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Total', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                AmountText(st.total, style: tt.titleSmall),
              ]),
            ),
          ),
        ]),
      ),
    );
    final legend = Column(children: [for (final e in cats) _LegendRow(category: e.key, amount: e.value, total: st.total)]);
    // Side by side normally; the legend goes under the donut at large text sizes so the names have room.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    return SectionCard(
      title: 'By category',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (stacked) ...[Center(child: chart), const SizedBox(height: Space.m), legend]
        else
          Row(children: [chart, const SizedBox(width: Space.m), Expanded(child: legend)]),
        const SizedBox(height: Space.s),
        summary,
      ]),
    );
  }
}

/// A colour key, the category's icon and name, its share and its amount.
class _LegendRow extends StatelessWidget {
  final String category;
  final double amount, total;
  const _LegendRow({required this.category, required this.amount, required this.total});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pct = (amount / total * 100).round();
    return Semantics(
      container: true,
      label: '$category, $pct%, ${formatMoney(amount)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(children: [
          Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(color: categoryColorOf(context, category), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: Space.s),
          CategoryIcon(category),
          const SizedBox(width: Space.s),
          Expanded(child: Text(category, maxLines: 2, overflow: TextOverflow.ellipsis)),
          Text('$pct%', style: money(Theme.of(context).textTheme.labelMedium)?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(width: Space.s),
          AmountText(amount),
        ]),
      ),
    );
  }
}
