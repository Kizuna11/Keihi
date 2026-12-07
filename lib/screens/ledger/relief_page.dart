// Tax relief page: every relief for a year as swipeable cards (or a plain list) with its tagged items and LHDN limit.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/relief.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/relief_card.dart';
import '../../widgets/section_card.dart';
import '../scan/review_page.dart';
import 'year_summary_page.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/skeleton.dart';

/// Every tagged item for a year, grouped by relief, with the YA limits.
class ReliefPage extends StatefulWidget {
  final int year;
  const ReliefPage({super.key, required this.year});

  @override
  State<ReliefPage> createState() => _ReliefPageState();
}

class _ReliefPageState extends State<ReliefPage> {
  late final Future<ReliefRules> _rules = Repo.loadReliefs(widget.year);
  bool _cards = true; // swipeable cards, or the plain list (easier with a screen reader)

  @override
  Widget build(BuildContext context) {
    final year = widget.year;
    return Scaffold(
      appBar: AppBar(title: Text('Tax relief $year'), actions: [
        IconButton(
          tooltip: 'Year summary',
          icon: const Icon(Icons.summarize_outlined),
          onPressed: () => openPage(context, YearSummaryPage(year: year)),
        ),
        IconButton(
          tooltip: _cards ? 'Show as a list' : 'Show as cards',
          icon: Icon(_cards ? Icons.view_list_outlined : Icons.view_carousel_outlined),
          onPressed: () => setState(() => _cards = !_cards),
        ),
      ]),
      body: FutureBuilder<ReliefRules>(
        future: _rules,
        builder: (c, r) => StreamBuilder<List<Txn>>(
          stream: Repo.txns(),
          builder: (c, s) {
            if (!s.hasData || !r.hasData) return const ListSkeleton(card: true);
            return ReliefOverview(
                rules: r.data!, year: year, items: reliefItemsByKey(s.data!, year), cards: _cards);
          },
        ),
      ),
    );
  }
}

/// The rules note, then every relief (tagged or not) as swipeable cards or as the plain list. Both show the same
/// numbers: each relief's total is the sum of its tagged items' prices.
class ReliefOverview extends StatelessWidget {
  final ReliefRules rules;
  final int year;
  final Map<String, List<(Txn, TxnItem)>> items; // from reliefItemsByKey
  final bool cards;
  const ReliefOverview({super.key, required this.rules, required this.year, required this.items, required this.cards});

  @override
  Widget build(BuildContext context) {
    final reliefs = reliefsToShow(rules.reliefs, items.keys);
    if (!cards) {
      return ListView(padding: const EdgeInsets.only(top: Space.s, bottom: Space.l), children: [
        ReliefRulesInfo(rules: rules, year: year),
        for (final relief in reliefs) _ReliefSection(relief: relief, items: items[relief.key] ?? const []),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.only(top: Space.s), child: ReliefRulesInfo(rules: rules, year: year)),
      Expanded(child: _ReliefCarousel(reliefs: reliefs, items: items)),
    ]);
  }
}

/// How much of a relief's yearly limit is used. [fraction] fills the ring (0 to 1); over the limit it stays full.
class ReliefProgress {
  final double used, limit;
  const ReliefProgress(this.used, this.limit);

  double get fraction => limit <= 0 ? (used > 0 ? 1 : 0) : (used / limit).clamp(0, 1).toDouble();
  double get left => math.max(0, limit - used);
  bool get over => used > limit;
  double get overBy => math.max(0, used - limit);
  bool get full => limit > 0 ? used >= limit : used > 0;
  int get percent => (fraction * 100).round();
}

/// One card per relief, side by side, with page dots under them.
class _ReliefCarousel extends StatefulWidget {
  final List<Relief> reliefs;
  final Map<String, List<(Txn, TxnItem)>> items;
  const _ReliefCarousel({required this.reliefs, required this.items});

  @override
  State<_ReliefCarousel> createState() => _ReliefCarouselState();
}

class _ReliefCarouselState extends State<_ReliefCarousel> {
  final _pages = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = widget.reliefs.length;
    return Column(children: [
      Expanded(
        child: PageView.builder(
          controller: _pages,
          itemCount: n,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (c, i) {
            final relief = widget.reliefs[i];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xs),
              child: ReliefCardPage(relief: relief, items: widget.items[relief.key] ?? const []),
            );
          },
        ),
      ),
      // Page dots; screen readers hear "Relief 2 of 11" instead.
      Semantics(
        label: 'Relief ${_page + 1} of $n',
        excludeSemantics: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.m + MediaQuery.paddingOf(context).bottom),
          child: Wrap(alignment: WrapAlignment.center, spacing: Space.s, runSpacing: Space.s, children: [
            for (var i = 0; i < n; i++)
              AnimatedContainer(
                duration: Motion.short,
                width: i == _page ? 20 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _page ? cs.primary : cs.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }
}

/// One relief on a card: what it covers, a ring with the amount used out of the yearly limit, the amount left,
/// and the tagged items (tap one to open its transaction). It scrolls at large font sizes.
class ReliefCardPage extends StatelessWidget {
  final Relief relief;
  final List<(Txn, TxnItem)> items;
  const ReliefCardPage({super.key, required this.relief, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final small = tt.bodyMedium!.copyWith(color: cs.onSurfaceVariant);
    final p = ReliefProgress(items.fold(0, (a, e) => a + e.$1.rmOf(e.$2)), relief.limit);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListView(padding: const EdgeInsets.all(Space.m), children: [
        Row(children: [
          Icon(reliefIcon(relief.key), color: cs.primary),
          const SizedBox(width: Space.s),
          Expanded(child: Text(relief.key, style: tt.titleLarge)),
        ]),
        const SizedBox(height: Space.xs),
        Text(relief.covers, style: small),
        if (relief.note.isNotEmpty) Text(relief.note, style: small.copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: Space.l),
        Center(child: ReliefRing(progress: p)),
        const SizedBox(height: Space.m),
        Text('${formatMoney(p.used)} / ${formatMoney(p.limit)}',
            textAlign: TextAlign.center, style: money(tt.titleMedium)),
        Text(p.over ? '${formatMoney(p.overBy)} over the limit' : '${formatMoney(p.left)} left',
            textAlign: TextAlign.center,
            style: money(tt.bodyMedium)?.copyWith(color: p.over ? cs.error : cs.onSurfaceVariant)),
        const SizedBox(height: Space.m),
        const Divider(),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.m),
            child: Text('No items tagged yet.', textAlign: TextAlign.center, style: small),
          ),
        for (final (t, i) in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${storeLabel(t.store)} • ${formatDay(t.date)}'),
            trailing: AmountText(t.rmOf(i), style: tt.titleSmall),
            onTap: () => openPage(context, ReviewPage.edit(t)),
          ),
      ]),
    );
  }
}

/// Ring showing the share of the yearly limit used, with the percentage inside.
class ReliefRing extends StatelessWidget {
  final ReliefProgress progress;
  final double size;
  const ReliefRing({super.key, required this.progress, this.size = 140});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final p = progress;
    return Semantics(
      label: '${formatMoney(p.used)} used of ${formatMoney(p.limit)}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(
            value: p.fraction,
            strokeWidth: 12,
            strokeCap: StrokeCap.round,
            backgroundColor: cs.surfaceContainerHighest,
            color: p.over ? cs.error : (p.full ? cs.tertiary : cs.primary),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(Space.l),
              child: FittedBox(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${p.percent}%', style: money(tt.headlineMedium)),
                  Text('used', style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The loaded reliefs, then any relief that items are tagged with but the loaded list no longer has.
List<Relief> reliefsToShow(List<Relief> loaded, Iterable<String> taggedKeys) => [
      ...loaded,
      for (final k in taggedKeys)
        if (!loaded.any((r) => r.key == k)) ?reliefOf(k),
    ];

/// Which rules are in use, and that the tags are a guide only.
class ReliefRulesInfo extends StatelessWidget {
  final ReliefRules rules;
  final int year;
  const ReliefRulesInfo({super.key, required this.rules, required this.year});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final updated = rules.updatedAt;
    final basedOn = rules.builtIn
        ? 'Based on the built-in defaults (LHDN YA ${rules.year}).'
        : 'Based on LHDN YA ${rules.year}${updated == null ? '' : ', last updated ${formatDay(updated)}'}.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(basedOn, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: Space.xs),
        Text(
          '${year == rules.year ? '' : 'Limits may differ for $year. '}'
          'Guide only. Please confirm with LHDN before filing. Keep the original receipts for 7 years. '
          'Medical bills for parents must be tagged by hand on the receipt.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
      ]),
    );
  }
}

/// One relief: what it covers, its limit bar and the tagged items.
class _ReliefSection extends StatelessWidget {
  final Relief relief;
  final List<(Txn, TxnItem)> items;
  const _ReliefSection({required this.relief, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodyMedium!.copyWith(color: cs.onSurfaceVariant);
    return SectionCard(
      title: relief.key,
      trailing: Icon(reliefIcon(relief.key), color: cs.primary),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(relief.covers, style: small),
        if (relief.note.isNotEmpty) Text(relief.note, style: small.copyWith(fontStyle: FontStyle.italic)),
        ReliefBar(relief, items.fold(0, (a, p) => a + p.$1.rmOf(p.$2))),
        for (final (t, i) in items)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${storeLabel(t.store)} • ${formatDay(t.date)}'),
            trailing: AmountText(t.rmOf(i), style: Theme.of(context).textTheme.titleSmall),
            onTap: () => openPage(context, ReviewPage.edit(t)),
          ),
      ]),
    );
  }
}
