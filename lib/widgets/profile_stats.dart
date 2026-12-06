// Profile's stats row: receipts this month, items tagged for tax relief this year and the total tracked this month.
import 'package:flutter/material.dart';
import '../models/month_stats.dart';
import '../models/txn.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'relief_card.dart';

/// Computed from the saved transactions only, with the same rules as the Ledger and the Tax relief page:
/// a month's receipts and total come from [MonthStats], tagged items from [reliefItemsByKey].
class ProfileStats {
  final int receiptsThisMonth;
  final int reliefItemsThisYear;
  final double totalThisMonth;
  const ProfileStats({required this.receiptsThisMonth, required this.reliefItemsThisYear, required this.totalThisMonth});

  factory ProfileStats.of(List<Txn> all, DateTime now) {
    final st = MonthStats(all, monthOf(now), now);
    return ProfileStats(
      receiptsThisMonth: st.count,
      reliefItemsThisYear: reliefItemsByKey(all, now.year).values.fold(0, (n, items) => n + items.length),
      totalThisMonth: st.total,
    );
  }
}

/// Three tiles side by side; each value shrinks rather than being cut off, and each label wraps.
class ProfileStatsRow extends StatelessWidget {
  final ProfileStats stats;
  const ProfileStatsRow(this.stats, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.m),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _Stat('${stats.receiptsThisMonth}', 'Receipts this month')),
            const SizedBox(width: Space.s),
            Expanded(child: _Stat('${stats.reliefItemsThisYear}', 'Tax relief items this year')),
            const SizedBox(width: Space.s),
            Expanded(child: _Stat(formatMoney(stats.totalThisMonth), 'Tracked this month')),
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Space.m, horizontal: Space.s),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: Radii.medium,
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: money(tt.titleLarge))),
          const SizedBox(height: Space.xs),
          Text(label, textAlign: TextAlign.center, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
