// Tax relief (LHDN) widgets: per-relief progress bar and the dashboard's yearly relief card.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import '../models/relief.dart';
import '../models/txn.dart';
import '../screens/ledger/relief_page.dart';
import '../utils/format.dart';
import 'category_style.dart';
import 'dialogs.dart';
import 'section_card.dart';

/// Tagged items for [year], grouped by relief: relief key → (transaction, item) pairs.
Map<String, List<(Txn, TxnItem)>> reliefItemsByKey(List<Txn> all, int year) {
  final out = <String, List<(Txn, TxnItem)>>{};
  for (final t in all) {
    if (t.date.year != year) continue;
    for (final i in t.items) {
      if (i.relief.isNotEmpty) (out[i.relief] ??= []).add((t, i));
    }
  }
  return out;
}

class ReliefBar extends StatelessWidget {
  final Relief r;
  final double claimed;
  const ReliefBar(this.r, this.claimed, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final full = claimed >= r.limit;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(reliefIcon(r.key), size: 18, color: cs.primary),
          const SizedBox(width: Space.s),
          Expanded(child: Text(r.key)),
          Text('${formatMoney(claimed)} / ${formatMoney(r.limit)}',
              style: money(Theme.of(context).textTheme.labelMedium)?.copyWith(color: full ? cs.tertiary : null)),
        ]),
        const SizedBox(height: Space.xs),
        ClipRRect(
          borderRadius: Radii.small,
          child: LinearProgressIndicator(
              minHeight: 6, value: (claimed / r.limit).clamp(0, 1).toDouble(), color: full ? cs.tertiary : null),
        ),
      ]),
    );
  }
}

class ReliefCard extends StatelessWidget {
  final List<Txn> all;
  final int year;
  const ReliefCard({super.key, required this.all, required this.year});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = reliefItemsByKey(all, year);
    final sums = {for (final e in items.entries) e.key: e.value.fold<double>(0, (a, p) => a + p.$1.rmOf(p.$2))};
    final total = sums.values.fold<double>(0, (a, v) => a + v);
    return SectionCard(
      title: 'Tax relief $year',
      trailing: TextButton(
          onPressed: () => openPage(context, ReliefPage(year: year)),
          child: const Text('Details')),
      child: total == 0
          ? Text(
              'No tax relief items yet. Books, gadgets, sports gear, medical bills and similar items are '
              'tagged automatically when you scan a receipt.',
              style: TextStyle(color: cs.onSurfaceVariant))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${formatMoney(total)} in receipts you may be able to claim',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: Space.xs),
              for (final r in reliefsToShow(ReliefRules.current.reliefs, sums.keys))
                if ((sums[r.key] ?? 0) > 0) ReliefBar(r, sums[r.key]!),
            ]),
    );
  }
}
