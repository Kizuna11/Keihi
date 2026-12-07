// Learned stores grouped at read time: a normalised store key, grouping of duplicate entries, matching by alias, likely duplicates, and the writes for rename, merge and category changes. Pure Dart; stored data is never changed without the user.
import '../models/txn.dart';
import '../utils/format.dart';
import 'store_memory.dart';

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', 'œ': 'oe', 'æ': 'ae', 'ß': 'ss',
};

/// Company words and tags that don't tell stores apart.
const _companyWords = {'sdn', 'bhd', 'berhad', 'plc', 'ltd', 'limited', 'inc', 'corp', 'llc'};

/// For display grouping and matching only (the stored key is still Repo.storeKey): lower case, no accents, no
/// punctuation, single spaces, and without company words and tags such as "SDN BHD", "BHD", "(H)", "(M)", a
/// company number in brackets and trailing commas. "MR. D.I.Y,(H) SDN. BHD," and "Mr DIY" are both "mr diy".
String normStoreKey(String name) {
  var s = name.toLowerCase();
  s = s.split('').map((c) => _accents[c] ?? c).join();
  s = s.replaceAll(RegExp(r'\([a-z0-9\- ]{1,12}\)'), ' '); // (H), (M), (123456-X)
  s = s.replaceAll(RegExp(r"[.'’]"), ''); // D.I.Y -> DIY, McDonald's -> mcdonalds
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  final words = s.split(' ').where((w) => w.isNotEmpty && !_companyWords.contains(w)).toList();
  return words.join(' ');
}

/// Every name an entry is known by: as read, as corrected, and its aliases.
Iterable<String> namesOf(StoreMemory m) => {m.from, m.to, ...m.aliases}.where((n) => n.trim().isNotEmpty);

/// One store as the user sees it: one or more stored entries that are the same store.
class StoreGroup {
  final List<StoreMemory> entries; // the main entry first
  const StoreGroup(this.entries);

  StoreMemory get primary => entries.first;
  String get name => primary.name;
  String get label => storeLabel(name);
  String get key => normStoreKey(name);
  List<String> get keys => [for (final e in entries) e.key];

  /// The category Keihi files it under: the main entry's, else the first one set ('' when none).
  String get category => entries.map((e) => e.category).firstWhere((c) => c.isNotEmpty, orElse: () => '');
  int get scans => entries.fold(0, (a, e) => a + e.scans);
  Set<String> get normNames => {for (final e in entries) for (final n in namesOf(e)) normStoreKey(n)}..remove('');

  /// Several stored entries for the same store (e.g. "FamilyMart" twice).
  bool get isDuplicate => entries.length > 1;

  /// Stores the user said are not the same as this one.
  Set<String> get notSame => {for (final e in entries) ...e.notSame};
}

int _rank(StoreMemory a, StoreMemory b) {
  if ((a.category.isEmpty) != (b.category.isEmpty)) return a.category.isEmpty ? 1 : -1;
  if (a.scans != b.scans) return b.scans.compareTo(a.scans);
  return (b.updatedAt ?? DateTime(2000)).compareTo(a.updatedAt ?? DateTime(2000));
}

/// Groups entries that share a normalised name (as read, corrected, or an alias). Most used first.
List<StoreGroup> groupStores(Iterable<StoreMemory> memories) {
  final list = memories.where((m) => namesOf(m).isNotEmpty).toList();
  final parent = List.generate(list.length, (i) => i);
  int find(int i) => parent[i] == i ? i : (parent[i] = find(parent[i]));
  final byName = <String, int>{};
  for (final (i, m) in list.indexed) {
    for (final n in namesOf(m)) {
      final k = normStoreKey(n);
      if (k.isEmpty) continue;
      final j = byName[k];
      if (j == null) {
        byName[k] = i;
      } else {
        parent[find(i)] = find(j);
      }
    }
  }
  final groups = <int, List<StoreMemory>>{};
  for (final (i, m) in list.indexed) {
    (groups[find(i)] ??= []).add(m);
  }
  final out = [for (final g in groups.values) StoreGroup(g..sort(_rank))];
  return out
    ..sort((a, b) => a.scans != b.scans ? b.scans.compareTo(a.scans) : a.label.toLowerCase().compareTo(b.label.toLowerCase()));
}

/// The learned entry for a store name, for scanning and saving. Memory priority is unchanged: an exact stored key
/// first (Repo.storeKey), then a corrected name, then an alias (a garbled spelling the user renamed), then the same
/// normalised name. For a group, its main entry (the one with the category).
StoreMemory? findMemory(Map<String, StoreMemory> memories, String store, String Function(String) storeKey) {
  final k = storeKey(store);
  if (k.isEmpty) return null;
  if (memories[k] case final m?) return m;
  for (final m in memories.values) {
    if (m.to.isNotEmpty && storeKey(m.to) == k) return m;
  }
  for (final m in memories.values) {
    if (m.aliases.any((a) => storeKey(a) == k)) return m;
  }
  final norm = normStoreKey(store);
  if (norm.isEmpty) return null;
  for (final g in groupStores(memories.values)) {
    if (g.normNames.contains(norm)) return g.primary;
  }
  return null;
}

/// The saved receipts from this store (by any of its names).
List<Txn> receiptsOf(StoreGroup g, Iterable<Txn> txns) {
  final names = g.normNames;
  return [for (final t in txns) if (names.contains(normStoreKey(t.store))) t];
}

/// "Used in N receipts, last seen 3 Dec 2026".
({int count, DateTime? last}) usageOf(StoreGroup g, Iterable<Txn> txns) {
  final r = receiptsOf(g, txns);
  DateTime? last;
  for (final t in r) {
    if (last == null || t.date.isAfter(last)) last = t.date;
  }
  return (count: r.length, last: last);
}

/// Receipts whose category changes with "Also update N past receipts": those of the store not already in it.
List<Txn> receiptsToRecategorize(StoreGroup g, Iterable<Txn> txns, String category) =>
    [for (final t in receiptsOf(g, txns)) if (t.category != category && t.id != null) t];

/// Edit distance (Levenshtein), for spotting misread names such as "fresh coice" and "fresh choice".
int editDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Two names close enough to ask about: at most 1 edit for short names, 2 from 8 letters, never for very short ones.
bool similarNames(String a, String b) {
  if (a == b) return true;
  final n = a.length < b.length ? a.length : b.length;
  if (n < 4) return false;
  return editDistance(a, b) <= (n >= 8 ? 2 : 1);
}

/// A suggested merge: [group] has several entries (same normalised name), or [group] and [other] have very similar
/// names. The user always confirms; "Not the same" hides a pair.
class DuplicateSuggestion {
  final StoreGroup group;
  final StoreGroup? other;
  const DuplicateSuggestion(this.group, [this.other]);
}

List<DuplicateSuggestion> duplicateSuggestions(List<StoreGroup> groups) {
  final out = <DuplicateSuggestion>[for (final g in groups) if (g.isDuplicate) DuplicateSuggestion(g)];
  for (var i = 0; i < groups.length; i++) {
    for (var j = i + 1; j < groups.length; j++) {
      final a = groups[i], b = groups[j];
      if (a.notSame.any(b.keys.contains) || b.notSame.any(a.keys.contains)) continue;
      if (a.normNames.any((x) => b.normNames.any((y) => similarNames(x, y)))) out.add(DuplicateSuggestion(a, b));
    }
  }
  return out;
}

/// The "Needs attention" filter: duplicates, stores filed under Others, and entries with no category.
bool needsAttention(StoreGroup g, List<DuplicateSuggestion> suggestions) =>
    g.isDuplicate ||
    g.category.isEmpty ||
    g.category == 'Others' ||
    suggestions.any((s) => s.other != null && (identical(s.group, g) || identical(s.other, g)));

/// Writes for merging [from] into [into]: the kept entry gets every other name as an alias, the items it doesn't
/// have and the scans; the other entries are deleted. Category and corrected name stay the kept entry's.
({String key, Map<String, dynamic> update, List<String> delete}) mergeWrites(StoreGroup into, StoreGroup from) {
  final keep = into.primary;
  final others = [...into.entries.skip(1), ...from.entries];
  final aliases = {...keep.aliases, for (final e in others) ...namesOf(e)}
    ..removeWhere((n) => n == keep.from || n == keep.to);
  final items = <String, dynamic>{
    for (final e in others)
      for (final MapEntry(:key, :value) in e.items.entries) key: {'n': value.name, 'r': value.relief},
    for (final MapEntry(:key, :value) in keep.items.entries) key: {'n': value.name, 'r': value.relief},
  };
  return (
    key: keep.key,
    update: {
      'aliases': aliases.toList(),
      if (keep.category.isEmpty && from.category.isNotEmpty) 'category': from.category,
      'items': items,
      'scans': into.scans + from.scans,
    },
    delete: [for (final e in others) e.key],
  );
}

/// Writes for "Rename": every entry of the store shows [name]; the old names are kept as aliases so the next scan
/// of the old (or garbled) spelling still matches.
Map<String, Map<String, dynamic>> renameWrites(StoreGroup g, String name) => {
      for (final e in g.entries)
        e.key: {
          'to': name,
          'aliases': {...e.aliases, ...namesOf(e)}.where((n) => n != name).toList(),
        },
    };
