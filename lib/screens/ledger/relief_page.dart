// Tax relief page: every tagged item for a year, grouped by relief, with the LHDN limits.
import 'package:flutter/material.dart';
import '../../models/relief.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/relief_card.dart';
import '../../widgets/section_card.dart';
import '../scan/review_page.dart';

/// Every tagged item for a year, grouped by relief, with the YA limits.
class ReliefPage extends StatelessWidget {
  final int year;
  const ReliefPage({super.key, required this.year});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('Tax relief $year')),
      body: StreamBuilder<List<Txn>>(
        stream: Repo.txns(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final items = reliefItemsByKey(s.data!, year);
          return ListView(padding: const EdgeInsets.only(top: 8, bottom: 16), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'Limits shown are for year of assessment $kReliefYear'
                '${year == kReliefYear ? '' : ' and may differ for $year'}. '
                'AI tags are a guide only: check each item against LHDN rules and keep the original receipts '
                'for 7 years. Medical bills for parents must be tagged by hand on the receipt.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ),
            for (final r in kReliefs)
              SectionCard(
                title: r.key,
                trailing: Icon(reliefIcon(r.key), color: cs.primary),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.covers, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                  ReliefBar(r, (items[r.key] ?? const []).fold(0, (a, p) => a + p.$2.price)),
                  for (final (t, i) in items[r.key] ?? const <(Txn, TxnItem)>[])
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${storeLabel(t.store)} • ${formatDay(t.date)}'),
                      trailing: Text(formatMoney(i.price), style: const TextStyle(fontWeight: FontWeight.w600)),
                      onTap: () => openPage(context, ReviewPage.edit(t)),
                    ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
