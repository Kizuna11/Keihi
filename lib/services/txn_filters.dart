// UC02 (transactions list): the extra list filters (needs review, tax relief), kept apart from the UI for tests.
import '../models/txn.dart';

/// Transactions saved with "Save and check later" and not marked as checked yet.
List<Txn> needingReview(Iterable<Txn> txns) => [for (final t in txns) if (t.needsReview) t];

/// The different tax relief tags on a transaction's items, in item order.
List<String> reliefKeys(Txn t) => {for (final i in t.items) if (i.relief.isNotEmpty) i.relief}.toList();

/// True when at least one item has a tax relief tag.
bool hasRelief(Txn t) => t.items.any((i) => i.relief.isNotEmpty);

/// Transactions with at least one tax relief item (the "Tax relief" filter chip).
List<Txn> withRelief(Iterable<Txn> txns) => [for (final t in txns) if (hasRelief(t)) t];

/// The relief chips to show on a row: at most [max] of [reliefKeys], and how many more there are ("+n").
({List<String> shown, int more}) reliefChips(Txn t, {int max = 2}) {
  final keys = reliefKeys(t);
  return keys.length <= max ? (shown: keys, more: 0) : (shown: keys.sublist(0, max), more: keys.length - max);
}

/// Transactions with a warranty or return period that has not ended (the "Warranty" filter chip).
List<Txn> withWarranty(Iterable<Txn> txns, DateTime now) => [for (final t in txns) if (t.warrantyActive(now)) t];
