// UC06: decides each receipt item's tax relief tag: keyword rules first, then the AI's suggestion if allowed.
import '../models/relief.dart';
import '../models/txn.dart';
import 'relief_matcher.dart';

/// Decides one item's tag from the rules and the AI's suggestion (the item's current relief):
/// 1. a rule match wins ('rule');
/// 2. otherwise the AI's suggestion is kept ('ai') only if it is a known relief that may be tagged
///    automatically and whose excludes don't match the item;
/// 3. otherwise the item is left untagged.
/// The user's remembered choice is applied afterwards and beats both (see applyMemory in store_memory.dart).
TxnItem tagItem(TxnItem item, List<Relief> reliefs) {
  final match = matchRelief(item.name, reliefs);
  if (match != null) return item.withRelief(match.key, 'rule');
  final suggested = reliefs.where((r) => r.key == item.relief).firstOrNull;
  if (suggested != null && suggested.ai && !isExcludedFrom(item.name, suggested)) {
    return item.withRelief(suggested.key, 'ai');
  }
  return item.withRelief('', '');
}

/// [tagItem] for every item.
List<TxnItem> tagItems(List<TxnItem> items, List<Relief> reliefs) => [for (final i in items) tagItem(i, reliefs)];
