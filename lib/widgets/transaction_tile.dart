// One transaction row in a list: tap to edit, long press to fix the store name, swipe left to delete (with Undo).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/currency.dart';
import '../theme/keihi_theme.dart';
import '../models/txn.dart';
import '../screens/ledger/relief_page.dart';
import '../screens/scan/review_page.dart';
import '../services/receipt_photos.dart';
import '../services/reminders.dart';
import '../services/repo.dart';
import '../services/txn_filters.dart';
import '../utils/format.dart';
import 'amount_hero.dart';
import 'category_style.dart';
import 'dialogs.dart';
import 'amount_text.dart';

class TransactionTile extends StatelessWidget {
  final Txn t;
  const TransactionTile(this.t, {super.key});

  @override
  Widget build(BuildContext context) => Dismissible(
        key: ValueKey(t.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: Space.m),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.error, borderRadius: Radii.small),
          child: Icon(Icons.delete, color: Theme.of(context).colorScheme.onError),
        ),
        onDismissed: (_) {
          HapticFeedback.lightImpact();
          Repo.remove(t.id!);
          Reminders.instance.cancelWarranty(t.id!);
          final uid = Repo.uid;
          showSnack(context, 'Deleted ${t.store.isEmpty ? 'transaction' : t.store}',
                  actionLabel: 'Undo', onAction: () {
                    HapticFeedback.lightImpact();
                    Repo.add(t); // same id, so the kept photo still matches
                    Reminders.instance.warranty(t); // and its reminder comes back
                  })
              .closed
              // The receipt copy stays while Undo is offered, and is deleted once it isn't.
              .then((how) => ReceiptPhotos.instance
                  .afterSwipeDelete(uid, t.id!, undone: how == SnackBarClosedReason.action));
        },
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => openPage(context, ReviewPage.edit(t)),
          // The same edit screen, starting in the store name; saving it teaches the learned stores as any edit does.
          onLongPress: () {
            HapticFeedback.selectionClick();
            openPage(context, ReviewPage.edit(t, focusStore: true));
          },
          leading: CategoryAvatar(t.category),
          title: Row(children: [
            Flexible(child: Text(storeLabel(t.store), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (t.isManual) const TxnTag('Manual'),
            if (t.needsReview) TxnTag('Check', color: Theme.of(context).colorScheme.tertiary),
            if (t.warrantyDaysLeft(DateTime.now()) case final days?) WarrantyTag(days),
          ]),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${t.category} • ${formatDay(t.date)}${t.payment.isEmpty ? '' : ' • ${t.payment}'}',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            if (hasRelief(t)) _ReliefChips(t),
          ]),
          // Flies into the Total field when the details open. Another currency: its amount, smaller, below.
          trailing: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AmountHero(
                    id: t.id,
                    amount: t.amount,
                    child: AmountText(t.amount, style: Theme.of(context).textTheme.titleSmall)),
                if (t.isForeign)
                  Text(formatOriginal(t.currency, t.originalAmount!),
                      style: money(Theme.of(context).textTheme.labelSmall)
                          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ]),
        ),
      );
}

/// "Warranty" while one is active, "Warranty: 12 days" in the accent colour when it ends within 30 days.
class WarrantyTag extends StatelessWidget {
  final int daysLeft;
  const WarrantyTag(this.daysLeft, {super.key});

  static String textOf(int days) =>
      days > 30 ? 'Warranty' : (days == 0 ? 'Warranty ends today' : 'Warranty: ${days == 1 ? '1 day' : '$days days'}');

  @override
  Widget build(BuildContext context) => Semantics(
        label: daysLeft > 30 ? 'Warranty active' : 'Warranty ends in ${daysLeft == 1 ? '1 day' : '$daysLeft days'}',
        excludeSemantics: true,
        child: TxnTag(textOf(daysLeft), color: daysLeft <= 30 ? Theme.of(context).colorScheme.primary : null),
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
      margin: const EdgeInsets.only(left: Space.s),
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 1),
      decoration: BoxDecoration(border: Border.all(color: c), borderRadius: Radii.small),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c)),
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
          borderRadius: Radii.small,
          onTap: open,
          child: Container(
            margin: const EdgeInsets.only(top: Space.xs, right: Space.s),
            padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 2),
            decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: Radii.small),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 14, color: cs.onSecondaryContainer), const SizedBox(width: Space.xs)],
              Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSecondaryContainer)),
            ]),
          ),
        );
    return Wrap(children: [
      for (final k in chips.shown) chip(k, icon: reliefIcon(k)),
      if (chips.more > 0) chip('+${chips.more}'),
    ]);
  }
}
