// One transaction row in a list: tap to edit, swipe left to delete (with Undo).
import 'package:flutter/material.dart';
import '../models/txn.dart';
import '../screens/scan/review_page.dart';
import '../services/receipt_photos.dart';
import '../services/repo.dart';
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
              .then((how) {
            if (how != SnackBarClosedReason.action) ReceiptPhotos.instance.delete(uid, t.id!);
          });
        },
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => openPage(context, ReviewPage.edit(t)),
          leading: CategoryAvatar(t.category),
          title: Text(storeLabel(t.store), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${t.category} • ${formatDay(t.date)}${t.payment.isEmpty ? '' : ' • ${t.payment}'}',
              maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(formatMoney(t.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
}
