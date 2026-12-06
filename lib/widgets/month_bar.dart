// The "‹ November 2026 ›" bar and its month-grid picker sheet, used on the ledger and transactions pages.
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'sheet.dart';

/// Grid of months for one year (in a bottom sheet), with arrows to change year. Months after this one are disabled.
/// Returns the chosen month; with [allowAll], `DateTime(0)` means "all time".
Future<DateTime?> pickMonth(BuildContext context, DateTime? initial, {bool allowAll = false}) {
  final now = monthOf(DateTime.now());
  var year = (initial ?? now).year;
  return showKeihiSheet<DateTime>(
    context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final cs = Theme.of(c).colorScheme;
        return SheetBody(
          titleWidget: Row(children: [
            IconButton(
                tooltip: 'Previous year',
                onPressed: year > 2020 ? () => setState(() => year--) : null,
                icon: const Icon(Icons.chevron_left)),
            Expanded(child: Text('$year', textAlign: TextAlign.center, style: Theme.of(c).textTheme.headlineSmall)),
            IconButton(
                tooltip: 'Next year',
                onPressed: year < now.year ? () => setState(() => year++) : null,
                icon: const Icon(Icons.chevron_right)),
          ]),
          body: Wrap(spacing: Space.s, runSpacing: Space.s, alignment: WrapAlignment.center, children: [
            for (var m = 1; m <= 12; m++)
              Builder(builder: (_) {
                final d = DateTime(year, m);
                final label = Text(shortMonthName(m));
                const size = Size(88, 48);
                if (initial != null && d == monthOf(initial)) {
                  return FilledButton(
                      style: FilledButton.styleFrom(minimumSize: size), onPressed: () => confirmSheet(c, d), child: label);
                }
                return OutlinedButton(
                    onPressed: d.isAfter(now) ? null : () => confirmSheet(c, d),
                    style: OutlinedButton.styleFrom(minimumSize: size, side: BorderSide(color: cs.outlineVariant)),
                    child: label);
              }),
          ]),
          actions: [
            OverflowBar(alignment: MainAxisAlignment.center, spacing: Space.s, children: [
              if (allowAll) TextButton(onPressed: () => confirmSheet(c, DateTime(0)), child: const Text('All time')),
              TextButton(onPressed: () => confirmSheet(c, now), child: const Text('This month')),
            ]),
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
  final Color? foreground; // text and arrows, e.g. dark text on the Ledger's yellow header
  const MonthBar(
      {super.key, required this.month, required this.onChanged, this.allowAll = false, this.foreground});

  @override
  Widget build(BuildContext context) {
    final m = month;
    final now = monthOf(DateTime.now());
    final fg = foreground;
    // The arrows only light up while pressed: no hover or focus circle that stays after the tap (it lingered when
    // a mouse pointer, e.g. from a phone-link app, or focus stayed on the arrow).
    final pressed = (fg ?? Theme.of(context).colorScheme.onSurfaceVariant).withValues(alpha: 0.12);
    final arrowStyle = (fg == null
            ? IconButton.styleFrom()
            : IconButton.styleFrom(foregroundColor: fg, disabledForegroundColor: fg.withValues(alpha: 0.38)))
        .copyWith(
            overlayColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.pressed) ? pressed : Colors.transparent));
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.s),
      child: Row(children: [
        IconButton(
            style: arrowStyle,
            tooltip: 'Previous month',
            onPressed: m == null ? null : () => onChanged(DateTime(m.year, m.month - 1)),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: TextButton.icon(
            style: fg == null ? null : TextButton.styleFrom(foregroundColor: fg),
            onPressed: () async {
              final d = await pickMonth(context, m, allowAll: allowAll);
              if (d != null) onChanged(d.year == 0 ? null : d);
            },
            icon: const Icon(Icons.calendar_month),
            label: Text(m == null ? 'All time' : monthLabel(m),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: fg)),
          ),
        ),
        IconButton(
            style: arrowStyle,
            tooltip: 'Next month',
            onPressed: m == null || !m.isBefore(now) ? null : () => onChanged(DateTime(m.year, m.month + 1)),
            icon: const Icon(Icons.chevron_right)),
      ]),
    );
  }
}
