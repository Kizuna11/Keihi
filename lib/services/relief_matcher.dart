// UC06: tags receipt items with an LHDN tax relief using keyword rules, before trusting the AI. Plain Dart.
import '../models/relief.dart';

/// Which relief a rule picked for an item, and the keyword that matched.
class ReliefMatch {
  final String key;
  final String keyword;
  const ReliefMatch(this.key, this.keyword);

  @override
  bool operator ==(Object other) => other is ReliefMatch && other.key == key && other.keyword == keyword;
  @override
  int get hashCode => Object.hash(key, keyword);
  @override
  String toString() => 'ReliefMatch($key, "$keyword")';
}

/// Lower case, punctuation turned into spaces, single spaces: "E-Book (2nd ed.)" → "e book 2nd ed".
String normaliseForMatch(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

List<String> _words(String s) {
  final n = normaliseForMatch(s);
  return n.isEmpty ? const [] : n.split(' ');
}

/// One word of the item equals one word of the phrase, allowing a simple plural either way
/// ("racket"/"rackets", "shoe"/"shoes"). Words under 3 letters must match exactly ("gp" is not "gps").
bool _sameWord(String item, String phrase) {
  if (item == phrase) return true;
  if (phrase.length < 3 || item.length < 3) return false;
  return item == '${phrase}s' || item == '${phrase}es' || phrase == '${item}s';
}

/// True if [phrase] appears in [item] as whole consecutive words ("book" is in "story book", not "bookmarked").
bool _containsPhrase(List<String> item, String phrase) {
  final p = _words(phrase);
  if (p.isEmpty || p.length > item.length) return false;
  for (var start = 0; start + p.length <= item.length; start++) {
    var all = true;
    for (var j = 0; j < p.length && all; j++) {
      all = _sameWord(item[start + j], p[j]);
    }
    if (all) return true;
  }
  return false;
}

/// The relief an item qualifies for by the rules, or null when no rule decides it.
/// - Any matching exclude (from any relief) wins and gives null: "sports shoes", "GP consultation".
/// - Reliefs with ai == false (e.g. Parents medical) are never tagged automatically.
/// - If several reliefs match, the longer, more specific keyword wins; a tie gives null, so the AI or the
///   user decides.
ReliefMatch? matchRelief(String itemName, List<Relief> reliefs) {
  final item = _words(itemName);
  if (item.isEmpty) return null;
  for (final r in reliefs) {
    if (r.excludes.any((e) => _containsPhrase(item, e))) return null;
  }
  ReliefMatch? best;
  var bestLength = 0;
  var tie = false;
  for (final r in reliefs) {
    if (!r.ai) continue;
    for (final k in r.keywords) {
      if (!_containsPhrase(item, k)) continue;
      final length = normaliseForMatch(k).length;
      if (length > bestLength) {
        best = ReliefMatch(r.key, k);
        bestLength = length;
        tie = false;
      } else if (length == bestLength && best != null && best.key != r.key) {
        tie = true;
      }
    }
  }
  return tie ? null : best;
}

/// True if any of [relief]'s excludes appears in the item name (used to reject an AI suggestion).
bool isExcludedFrom(String itemName, Relief relief) {
  final item = _words(itemName);
  return relief.excludes.any((e) => _containsPhrase(item, e));
}
