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

/// Three big numbers with small labels in one soft card, split by hairlines. Each value shrinks rather than being
/// cut off, and each label wraps.
class ProfileStatsRow extends StatelessWidget {
  final ProfileStats stats;
  const ProfileStatsRow(this.stats, {super.key});

  static const labels = ['Receipts this month', 'Tax relief items this year', 'Total tracked this month'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final values = ['${stats.receiptsThisMonth}', '${stats.reliefItemsThisYear}', formatMoney(stats.totalThisMonth)];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      // Not one semantics node: each value is read on its own, with its label.
      child: Card(
        semanticContainer: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.m, horizontal: Space.xs),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) VerticalDivider(width: 1, color: cs.outlineVariant.withValues(alpha: 0.6)),
                Expanded(child: _Stat(values[i], labels[i])),
              ],
            ]),
          ),
        ),
      ),
    );
  }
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: money(tt.headlineSmall)?.copyWith(fontWeight: FontWeight.w800))),
          const SizedBox(height: Space.xs),
          Text(label, textAlign: TextAlign.center, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
