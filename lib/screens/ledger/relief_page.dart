// Tax relief page: every tagged item for a year, grouped by relief, with the LHDN limits.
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

/// Every tagged item for a year, grouped by relief, with the YA limits.
class ReliefPage extends StatefulWidget {
  final int year;
  const ReliefPage({super.key, required this.year});

  @override
  State<ReliefPage> createState() => _ReliefPageState();
}

class _ReliefPageState extends State<ReliefPage> {
  late final Future<ReliefRules> _rules = Repo.loadReliefs(widget.year);

  @override
  Widget build(BuildContext context) {
    final year = widget.year;
    return Scaffold(
      appBar: AppBar(title: Text('Tax relief $year')),
      body: FutureBuilder<ReliefRules>(
        future: _rules,
        builder: (c, r) => StreamBuilder<List<Txn>>(
          stream: Repo.txns(),
          builder: (c, s) {
            if (!s.hasData || !r.hasData) return const Center(child: CircularProgressIndicator());
            final rules = r.data!;
            final items = reliefItemsByKey(s.data!, year);
            return ListView(padding: const EdgeInsets.only(top: Space.s, bottom: Space.l), children: [
              ReliefRulesInfo(rules: rules, year: year),
              for (final relief in reliefsToShow(rules.reliefs, items.keys))
                _ReliefSection(relief: relief, items: items[relief.key] ?? const []),
            ]);
          },
        ),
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
        ReliefBar(relief, items.fold(0, (a, p) => a + p.$2.price)),
        for (final (t, i) in items)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${storeLabel(t.store)} • ${formatDay(t.date)}'),
            trailing: Text(formatMoney(i.price), style: money(Theme.of(context).textTheme.titleSmall)),
            onTap: () => openPage(context, ReviewPage.edit(t)),
          ),
      ]),
    );
  }
}
