// Malaysian income tax reliefs (LHDN) that receipt items can be tagged with, and the rules that tag them.

/// A Malaysian personal income tax relief (LHDN) that receipts can count towards.
class Relief {
  final String key; // stored on TxnItem.relief
  final double limit; // RM per year of assessment
  final String covers; // shown in the app
  final bool ai; // false: never tagged automatically (e.g. Gemini can't tell who the patient is)
  final List<String> keywords; // words or phrases in an item name that qualify (see relief_matcher.dart)
  final List<String> excludes; // words or phrases that must NOT qualify; an exclude match beats any keyword
  final String note; // optional extra condition shown to the user, '' if none
  const Relief(this.key, this.limit, this.covers,
      {this.ai = true, this.keywords = const [], this.excludes = const [], this.note = ''});

  Map<String, dynamic> toMap() => {
        'key': key,
        'limit': limit,
        'covers': covers,
        'ai': ai,
        'keywords': keywords,
        'excludes': excludes,
        'note': note,
      };

  /// Null if the entry is malformed (no key or no positive limit).
  static Relief? fromMap(Object? m) {
    if (m is! Map) return null;
    final key = m['key'], limit = m['limit'];
    if (key is! String || key.trim().isEmpty || limit is! num || limit <= 0) return null;
    List<String> words(Object? v) => [
          if (v is List)
            for (final w in v)
              if (w is String && w.trim().isNotEmpty) w.trim()
        ];
    return Relief(key.trim(), limit.toDouble(), m['covers'] is String ? m['covers'] as String : '',
        ai: m['ai'] is bool ? m['ai'] as bool : true,
        keywords: words(m['keywords']),
        excludes: words(m['excludes']),
        note: m['note'] is String ? m['note'] as String : '');
  }
}

/// Reliefs for year of assessment 2026 (Budget 2026). Check LHDN every year and update this list.
/// These are the built-in defaults; the reliefs/{year} Firestore document replaces them when it loads.
/// Keywords and excludes are matched as whole words or phrases after lower-casing and removing punctuation.
const kReliefYear = 2026;
const kReliefs = [
  Relief('Lifestyle', 2500,
      'Books, e-books, magazines, newspapers; personal computer, laptop, smartphone or tablet; '
      'internet subscription in your name; skill-improvement course fees',
      keywords: [
        'book', 'ebook', 'e book', 'novel', 'textbook', 'magazine', 'newspaper', 'journal',
        'laptop', 'desktop computer', 'personal computer', 'macbook', 'chromebook',
        'smartphone', 'mobile phone', 'handphone', 'iphone', 'android tablet', 'galaxy tab', 'ipad',
        'internet', 'broadband', 'home fibre', 'fibre broadband',
      ],
      excludes: [
        'phone case', 'phone cover', 'casing', 'screen protector', 'tempered glass', 'charger', 'cable',
        'earphone', 'earbuds', 'headphone', 'power bank', 'phone holder', 'stand', 'mouse', 'keyboard',
        'sleeve', 'laptop bag', 'backpack',
        'exercise book', 'notebook', 'book cover', 'stationery', 'sim card', 'reload', 'top up',
        'video game', 'game console',
      ]),
  Relief('Sports', 1000,
      'Sports equipment; gym membership; entry or rental fees for sports facilities; '
      'sports competition registration; sports training fees',
      keywords: [
        'racket', 'racquet', 'shuttlecock', 'tennis ball', 'football', 'futsal ball', 'basketball', 'volleyball',
        'golf ball', 'golf club', 'yoga mat', 'dumbbell', 'kettlebell', 'treadmill', 'exercise bike',
        'swimming goggles', 'gym membership', 'gym fee', 'fitness membership', 'court rental', 'court booking',
        'court fee', 'swimming pool entry', 'sports training', 'coaching fee', 'marathon registration',
        'race registration', 'run registration',
      ],
      excludes: [
        'jersey', 't shirt', 'tshirt', 'shirt', 'shorts', 'pants', 'leggings', 'sports bra', 'socks', 'shoes',
        'sneakers', 'cap', 'sportswear', 'apparel', 'racket bag', 'sports bag', 'gym bag', 'golf bag',
        'protein', 'whey', 'supplement', 'isotonic', 'energy drink',
      ]),
  Relief('Medical', 10000,
      'Self, spouse or child: serious illness treatment, fertility treatment, NPRA-registered vaccines (up to RM1,000), '
      'dental treatment, full medical check-up, screening, self-test kits and health monitoring devices (up to RM1,000), '
      'mental health consultation, child learning disability diagnosis and therapy (up to RM10,000)',
      keywords: [
        'vaccine', 'vaccination', 'vaksin', 'dental', 'scaling', 'tooth filling', 'tooth extraction', 'root canal',
        'medical check up', 'medical checkup', 'health screening', 'full body check up', 'mammogram', 'pap smear',
        'blood test', 'self test kit', 'test kit', 'blood pressure monitor', 'glucometer', 'glucose meter',
        'oximeter', 'psychologist', 'psychiatrist', 'counselling', 'speech therapy', 'occupational therapy',
        'chemotherapy', 'dialysis', 'ivf', 'fertility treatment',
      ],
      excludes: [
        'gp', 'general practitioner', 'medical certificate', 'panadol', 'paracetamol', 'ibuprofen', 'strepsils',
        'cough', 'lozenge', 'flu', 'fever', 'vitamin', 'multivitamin', 'fish oil', 'mask', 'plaster', 'sanitizer',
        'floss', 'mouthwash', 'toothpaste', 'toothbrush',
      ],
      note: 'Vaccines up to RM1,000; check-ups, screening, test kits and monitoring devices up to RM1,000.'),
  Relief('Parents medical', 8000,
      'Medical treatment, special needs and carer costs for parents or grandparents (check-up up to RM1,000)',
      ai: false,
      keywords: ['parents medical', 'nursing home', 'caregiver', 'carer'],
      note: 'Only you can tag this: the app cannot tell who the patient is.'),
  Relief('Disability equipment', 6000,
      'Basic supporting equipment for a disabled self, spouse, child or parent (wheelchair, hearing aid, prosthetics)',
      keywords: ['wheelchair', 'hearing aid', 'prosthetic', 'prosthesis', 'artificial limb', 'crutches', 'walking frame'],
      excludes: ['battery']),
  Relief('Education', 7000,
      'Your own fees at a recognised institution; upskilling and self-enhancement courses up to RM2,000',
      keywords: ['semester fee', 'university fee', 'college fee', 'course fee', 'upskilling course'],
      excludes: ['school fee', 'tuition centre', 'uniform'],
      note: 'Upskilling and self-enhancement courses up to RM2,000.'),
  Relief('Childcare', 3000,
      'Fees for a registered childcare centre, kindergarten, day care or after-school transit centre (child aged 12 or below)',
      keywords: [
        'childcare', 'child care', 'taska', 'tadika', 'kindergarten', 'preschool', 'daycare', 'day care',
        'transit centre', 'after school care',
      ],
      excludes: ['diaper', 'milk powder', 'formula milk']),
  Relief('Breastfeeding', 1000, 'Breastfeeding equipment such as a breast pump and milk storage (once every 2 years)',
      keywords: ['breast pump', 'breastpump', 'breast milk storage', 'milk storage bag', 'breastmilk bag'],
      excludes: ['nursing bra'],
      note: 'Once every 2 years.'),
  Relief('Tourism', 1000,
      'Entrance tickets to tourist attractions, arts and cultural programmes in Malaysia (YA 2026 only)',
      keywords: [
        'entrance ticket', 'admission ticket', 'attraction ticket', 'theme park', 'zoo', 'aquarium', 'museum',
        'art gallery', 'cultural show',
      ],
      excludes: ['flight', 'air ticket', 'airline', 'bus ticket', 'train ticket', 'movie', 'cinema', 'parking'],
      note: 'YA 2026 only.'),
  Relief('EV & home', 2500,
      'EV charging facility installation, rental, purchase or subscription; food waste composting machine or grinder; '
      'home CCTV',
      keywords: ['ev charging', 'wallbox', 'food waste composter', 'composting machine', 'food waste grinder', 'cctv']),
  Relief('Insurance', 4000, 'Education or medical insurance or takaful premiums',
      keywords: ['medical insurance', 'education insurance', 'medical card', 'insurance premium', 'takaful'],
      excludes: ['car insurance', 'motor', 'travel insurance', 'home insurance', 'fire insurance', 'life insurance']),
];

/// The relief rules in use: the reliefs/{year} Firestore document when it loaded, otherwise the built-in list.
class ReliefRules {
  final int year;
  final DateTime? updatedAt;
  final String source; // e.g. "LHDN YA 2026"
  final List<Relief> reliefs;
  final bool builtIn; // true when these are the built-in defaults, not the Firestore document
  const ReliefRules({required this.year, required this.reliefs, this.updatedAt, this.source = '', this.builtIn = false});

  static const defaults = ReliefRules(year: kReliefYear, reliefs: kReliefs, source: 'built-in defaults', builtIn: true);

  /// Replaced by Repo.loadReliefs after sign-in. Everything that needs the reliefs reads this.
  static ReliefRules current = defaults;

  /// Reads a reliefs/{year} document. Malformed entries are skipped; null if nothing usable is left,
  /// so the caller keeps the built-in list.
  static ReliefRules? fromDoc(int year, Map<String, dynamic>? data) {
    if (data == null) return null;
    final list = data['reliefs'];
    if (list is! List) return null;
    final reliefs = [for (final m in list) ?Relief.fromMap(m)];
    if (reliefs.isEmpty) return null;
    final at = data['updatedAt'];
    DateTime? updatedAt;
    try {
      // A Firestore Timestamp, kept loose so this file doesn't depend on Firestore.
      updatedAt = at is DateTime ? at : (at == null ? null : (at as dynamic).toDate() as DateTime);
    } catch (_) {}
    return ReliefRules(
      year: data['year'] is int ? data['year'] as int : year,
      updatedAt: updatedAt,
      source: data['source'] is String ? data['source'] as String : 'LHDN YA $year',
      reliefs: reliefs,
    );
  }

  /// The document for this list, for uploading to Firestore (see tool/export_reliefs.dart).
  Map<String, dynamic> toDoc() => {'year': year, 'source': source, 'reliefs': [for (final r in reliefs) r.toMap()]};
}

/// The relief with this key in the current rules, or in the built-in list (so tags on older transactions keep
/// working if a key is later removed from the Firestore document). Null if it is not a relief key.
Relief? reliefOf(String key) {
  for (final r in [...ReliefRules.current.reliefs, ...kReliefs]) {
    if (r.key == key) return r;
  }
  return null;
}
