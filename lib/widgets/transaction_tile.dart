// One transaction row in a list: tap to edit, swipe left to delete (with Undo).
import 'package:flutter/material.dart';
import '../models/txn.dart';
import '../screens/ledger/relief_page.dart';
import '../screens/scan/review_page.dart';
import '../services/receipt_photos.dart';
import '../services/repo.dart';
import '../services/txn_filters.dart';
import '../utils/format.dart';
import 'category_style.dart';
import 'dialogs.dart';

class TransactionTile extends StatelessWidget {
  final Txn t;
  const TransactionTile(this.t, {super.key});

  @override
  Widget build(BuildContext context) => Dismissible(
        key: ValueKey(t.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        onDismissed: (_) {
          Repo.remove(t.id!);
          final uid = Repo.uid;
          showSnack(context, 'Deleted ${t.store.isEmpty ? 'transaction' : t.store}',
                  actionLabel: 'Undo', onAction: () => Repo.add(t)) // same id, so the kept photo still matches
              .closed
              // The receipt copy stays while Undo is offered, and is deleted once it isn't.
              .then((how) => ReceiptPhotos.instance
                  .afterSwipeDelete(uid, t.id!, undone: how == SnackBarClosedReason.action));
        },
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => openPage(context, ReviewPage.edit(t)),
          leading: CategoryAvatar(t.category),
          title: Row(children: [
            Flexible(child: Text(storeLabel(t.store), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (t.isManual) const TxnTag('Manual'),
            if (t.needsReview) TxnTag('Check', color: Theme.of(context).colorScheme.tertiary),
          ]),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${t.category} • ${formatDay(t.date)}${t.payment.isEmpty ? '' : ' • ${t.payment}'}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            if (hasRelief(t)) _ReliefChips(t),
          ]),
          trailing: Text(formatMoney(t.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
}

/// A small rounded label after a transaction's name, e.g. "Manual".
class TxnTag extends StatelessWidget {
  final String text;
  final Color? color; // defaults to the outline colour
  const TxnTag(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.outline;
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(border: Border.all(color: c), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 11, color: c)),
    );
  }
}

/// Up to two tax relief tags of a transaction and "+n" for the rest. Tapping one opens the Tax relief page.
class _ReliefChips extends StatelessWidget {
  final Txn t;
  const _ReliefChips(this.t);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chips = reliefChips(t);
    void open() => openPage(context, ReliefPage(year: t.date.year));
    Widget chip(String text, {IconData? icon}) => InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: open,
          child: Container(
            margin: const EdgeInsets.only(top: 4, right: 6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 12, color: cs.onSecondaryContainer), const SizedBox(width: 3)],
              Text(text, style: TextStyle(fontSize: 11, color: cs.onSecondaryContainer)),
            ]),
          ),
        );
    return Wrap(children: [
      for (final k in chips.shown) chip(k, icon: reliefIcon(k)),
      if (chips.more > 0) chip('+${chips.more}'),
    ]);
  }
}
