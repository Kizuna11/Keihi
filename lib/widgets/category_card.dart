// Pie chart and list of spending by category for one month (ledger dashboard).
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../utils/format.dart';
import 'category_style.dart';
import 'section_card.dart';

class CategoryCard extends StatelessWidget {
  final MonthStats st;
  const CategoryCard(this.st, {super.key});

  @override
  Widget build(BuildContext context) {
    final cats = st.byCat.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    return SectionCard(
      title: 'By category',
      child: Row(children: [
        SizedBox(
          width: 120,
          height: 120,
          child: PieChart(PieChartData(sectionsSpace: 2, centerSpaceRadius: 32, sections: [
            for (final e in cats)
              PieChartSectionData(value: e.value, color: categoryColor(e.key), radius: 24, showTitle: false),
          ])),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(children: [
            for (final e in cats)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  CategoryIcon(e.key),
                  const SizedBox(width: 8),
                  Expanded(child: Text(e.key)),
                  Text('${(e.value / st.total * 100).round()}%',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                  const SizedBox(width: 8),
                  Text(formatMoney(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}
