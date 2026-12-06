// Display-only tidying of merchant names in lists (spacing and capitals); the stored name, the learned-store keys and the text sent to the AI are never changed.

/// Short all-caps words that are ordinary words, not abbreviations, so they get title case like the rest.
const _plainShortWords = {'THE', 'AND', 'OF', 'AT', 'BY', 'IN', 'ON', 'FOR', 'TO'};

/// [raw] as shown in lists: trimmed, single spaces, and title case ("TESCO EXTRA" and "tesco extra" both become
/// "Tesco Extra"). Kept as they are: all-caps abbreviations (up to three letters, or with a dot or a digit, e.g.
/// "KFC", "SDN. BHD.", "(M)", "7-ELEVEN"), words already in mixed case ("McDonald's", "iPhone"), and numbers.
String displayMerchant(String raw) => raw.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map(_word).join(' ');

String _word(String w) {
  final letters = w.replaceAll(RegExp(r'[^A-Za-z]'), '');
  if (letters.isEmpty) return w; // numbers and symbols
  final upper = letters == letters.toUpperCase(), lower = letters == letters.toLowerCase();
  if (!upper && !lower) return w; // mixed case: written that way on purpose
  final abbreviation = upper &&
      !_plainShortWords.contains(letters) &&
      (letters.length <= 3 || w.contains('.') || w.contains(RegExp(r'\d')));
  if (abbreviation) return w;
  // Capital after the start, a hyphen, a slash, a bracket or "&" ("Mid-Valley", "(Jalan Ipoh)"); not after an
  // apostrophe ("Mcdonald's").
  return w.toLowerCase().replaceAllMapped(RegExp(r'(^|[-/(&])([a-z])'), (m) => '${m[1]}${m[2]!.toUpperCase()}');
}
