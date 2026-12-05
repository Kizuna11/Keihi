// The "‹ November 2026 ›" bar and its month-grid picker, used on the ledger and transactions pages.
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../utils/format.dart';

/// Grid of months for one year, with arrows to change year. Months after this one are disabled.
/// Returns the chosen month; with [allowAll], `DateTime(0)` means "all time".
Future<DateTime?> pickMonth(BuildContext context, DateTime? initial, {bool allowAll = false}) {
  final now = monthOf(DateTime.now());
  var year = (initial ?? now).year;
  return showDialog<DateTime>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final cs = Theme.of(c).colorScheme;
        return AlertDialog(
          title: Row(children: [
            IconButton(
                onPressed: year > 2020 ? () => setState(() => year--) : null, icon: const Icon(Icons.chevron_left)),
            Expanded(child: Text('$year', textAlign: TextAlign.center)),
            IconButton(
                onPressed: year < now.year ? () => setState(() => year++) : null,
                icon: const Icon(Icons.chevron_right)),
          ]),
          content: SizedBox(
            width: 300,
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              childAspectRatio: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (var m = 1; m <= 12; m++)
                  Builder(builder: (_) {
                    final d = DateTime(year, m);
                    final label = Text(shortMonthName(m));
                    if (initial != null && d == monthOf(initial)) {
                      return FilledButton(onPressed: () => Navigator.pop(c, d), child: label);
                    }
                    return OutlinedButton(
                        onPressed: d.isAfter(now) ? null : () => Navigator.pop(c, d),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: cs.outlineVariant)),
                        child: label);
                  }),
              ],
            ),
          ),
          actions: [
            if (allowAll) TextButton(onPressed: () => Navigator.pop(c, DateTime(0)), child: const Text('All time')),
            TextButton(onPressed: () => Navigator.pop(c, now), child: const Text('This month')),
          ],
        );
      },
    ),
  );
}

/// "‹  November 2026  ›" with a month picker in the middle. [month] null means all time (only with [allowAll]).
class MonthBar extends StatelessWidget {
  final DateTime? month;
  final ValueChanged<DateTime?> onChanged;
  final bool allowAll;
  const MonthBar({super.key, required this.month, required this.onChanged, this.allowAll = false});

  @override
  Widget build(BuildContext context) {
    final m = month;
    final now = monthOf(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Row(children: [
        IconButton(
            tooltip: 'Previous month',
            onPressed: m == null ? null : () => onChanged(DateTime(m.year, m.month - 1)),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: TextButton.icon(
            onPressed: () async {
              final d = await pickMonth(context, m, allowAll: allowAll);
              if (d != null) onChanged(d.year == 0 ? null : d);
            },
            icon: const Icon(Icons.calendar_month),
            label: Text(m == null ? 'All time' : monthLabel(m), style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        IconButton(
            tooltip: 'Next month',
            onPressed: m == null || !m.isBefore(now) ? null : () => onChanged(DateTime(m.year, m.month + 1)),
            icon: const Icon(Icons.chevron_right)),
      ]),
    );
  }
}
