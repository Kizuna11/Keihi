// Profile's "What Keihi has learned": learned stores (store to category), top categories and tax relief found, as chip groups.
import 'package:flutter/material.dart';
import '../memory/store_groups.dart';
import '../memory/store_memory.dart';
import '../models/txn.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'category_style.dart';
import 'relief_card.dart';

/// The three chip groups, from the signed-in user's own learned stores and transactions only.
class LearnedSummary {
  /// At most this many chips per group; the rest are counted in "+N more".
  static const maxChips = 8;

  /// One per store: duplicates ("FamilyMart" saved twice, "MR. D.I.Y,(H) SDN. BHD," and "Mr DIY") are one group.
  final List<({String store, String category, StoreGroup? group})> stores; // most scanned first
  final List<({String category, double total})> categories; // this year, most spent first
  final List<({String relief, int items})> reliefs; // this year, most items first
  const LearnedSummary({this.stores = const [], this.categories = const [], this.reliefs = const []});

  factory LearnedSummary.of(List<StoreMemory> memories, List<Txn> txns, DateTime now) {
    final stores = groupStores(memories);
    final byCat = <String, double>{};
    for (final t in txns) {
      if (t.date.year == now.year && t.amount > 0) byCat[t.category] = (byCat[t.category] ?? 0) + t.amount;
    }
    final cats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final reliefs = reliefItemsByKey(txns, now.year).entries.toList()
      ..sort((a, b) => b.value.length != a.value.length ? b.value.length.compareTo(a.value.length) : a.key.compareTo(b.key));
    return LearnedSummary(
      stores: [for (final g in stores) (store: g.label, category: g.category, group: g)],
      categories: [for (final e in cats) (category: e.key, total: e.value)],
      reliefs: [for (final e in reliefs) (relief: e.key, items: e.value.length)],
    );
  }

  bool get isEmpty => stores.isEmpty && categories.isEmpty && reliefs.isEmpty;

  /// How many of [count] items don't fit in a group.
  static int moreOf(int count) => count > maxChips ? count - maxChips : 0;
}

/// The three groups as chips, or a friendly empty state. Groups with nothing in them are left out.
class LearnedChips extends StatelessWidget {
  final LearnedSummary summary;
  final Widget? empty; // shown when nothing is learned yet
  /// Tapping a store chip (Teach Keihi: its category, Rename, Merge, Forget).
  final void Function(StoreGroup group)? onStore;
  const LearnedChips(this.summary, {super.key, this.empty, this.onStore});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    if (s.isEmpty) return empty ?? const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // No "+N more" for stores: Manage (the section's header) lists them all.
      if (s.stores.isNotEmpty)
        _Group('Learned stores', 0, [
          for (final e in s.stores.take(LearnedSummary.maxChips))
            _chip(context,
                icon: e.category.isEmpty ? const Icon(Icons.storefront_outlined, size: 18) : CategoryIcon(e.category),
                text: e.category.isEmpty ? '${e.store} · No category' : '${e.store} → ${e.category}',
                semantics: e.category.isEmpty ? '${e.store}, no category yet' : '${e.store}, filed as ${e.category}',
                onTap: e.group != null && onStore != null ? () => onStore!(e.group!) : null),
        ]),
      if (s.categories.isNotEmpty)
        _Group('Top categories', s.categories.length, [
          for (final e in s.categories.take(LearnedSummary.maxChips))
            _chip(context, icon: CategoryIcon(e.category), text: '${e.category} · ${formatMoney(e.total)}'),
        ]),
      if (s.reliefs.isNotEmpty)
        _Group('Tax relief found', s.reliefs.length, [
          for (final e in s.reliefs.take(LearnedSummary.maxChips))
            _chip(context,
                icon: Icon(reliefIcon(e.relief), size: 18, color: Theme.of(context).colorScheme.primary),
                text: '${e.relief} · ${e.items}',
                semantics: '${e.relief}, ${plural(e.items, 'item')}'),
        ]),
    ]);
  }

  Widget _chip(BuildContext context, {required Widget icon, required String text, String? semantics, VoidCallback? onTap}) =>
      Semantics(
        label: semantics ?? text,
        button: onTap != null,
        hint: onTap == null ? null : 'Change what Keihi learned',
        excludeSemantics: true,
        child: onTap == null
            ? Chip(
                avatar: icon,
                label: Text(text),
                visualDensity: VisualDensity.compact,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                side: BorderSide.none,
              )
            // Normal density keeps the 48 dp touch target (compact would make it 40).
            : ActionChip(
                avatar: icon,
                label: Text(text),
                onPressed: onTap,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                side: BorderSide.none,
              ),
      );
}

class _Group extends StatelessWidget {
  final String title;
  final int count;
  final List<Widget> chips;
  const _Group(this.title, this.count, this.chips);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final more = LearnedSummary.moreOf(count);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: Space.s),
        Wrap(spacing: Space.s, runSpacing: Space.s, children: [
          ...chips,
          if (more > 0)
            Chip(
              label: Text('+$more more'),
              visualDensity: VisualDensity.compact,
              backgroundColor: Colors.transparent,
              side: BorderSide(color: cs.outlineVariant),
            ),
        ]),
      ]),
    );
  }
}
