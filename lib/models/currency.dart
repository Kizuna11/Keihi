// Receipts in other currencies: the codes Keihi offers, a rough starting rate for each (a guess the user confirms), and how the original amount is shown. `amount` always stays in RM.
const kHomeCurrency = 'MYR';

/// Code -> name and a rough RM rate to start from. These are only guesses (no rates are fetched from the
/// internet): the review screen says so until the user confirms or changes the rate, and the last rate used for a
/// currency is remembered on the phone.
const kCurrencies = <String, ({String name, double guess})>{
  'MYR': (name: 'Malaysian ringgit', guess: 1),
  'USD': (name: 'US dollar', guess: 4.45),
  'SGD': (name: 'Singapore dollar', guess: 3.40),
  'EUR': (name: 'Euro', guess: 4.85),
  'GBP': (name: 'British pound', guess: 5.65),
  'AUD': (name: 'Australian dollar', guess: 2.90),
  'JPY': (name: 'Japanese yen', guess: 0.029),
  'CNY': (name: 'Chinese yuan', guess: 0.61),
  'HKD': (name: 'Hong Kong dollar', guess: 0.57),
  'THB': (name: 'Thai baht', guess: 0.13),
  'IDR': (name: 'Indonesian rupiah', guess: 0.00028),
  'KRW': (name: 'South Korean won', guess: 0.0032),
  'TWD': (name: 'New Taiwan dollar', guess: 0.14),
  'INR': (name: 'Indian rupee', guess: 0.052),
  'PHP': (name: 'Philippine peso', guess: 0.077),
  'VND': (name: 'Vietnamese dong', guess: 0.00017),
  'BND': (name: 'Brunei dollar', guess: 3.40),
  'AED': (name: 'UAE dirham', guess: 1.21),
  'SAR': (name: 'Saudi riyal', guess: 1.19),
};

/// A currency code from the AI or a stored document: three letters, upper case; 'RM' and anything else
/// unusable mean MYR.
String currencyOf(Object? v) {
  final c = (v ?? '').toString().trim().toUpperCase();
  if (c == 'RM' || !RegExp(r'^[A-Z]{3}$').hasMatch(c)) return kHomeCurrency;
  return c;
}

bool isForeign(String code) => code != kHomeCurrency;

/// The starting rate for [code]: the last one used on this phone, else the rough guess (1 for an unknown code,
/// which the user has to fill in).
double startingRate(String code, double? lastUsed) => lastUsed ?? kCurrencies[code]?.guess ?? 1;

/// "4.45", "4.4512", "0.029": at least 2 decimals, more for small rates (yen, rupiah), no trailing zeros.
String formatRate(double r) {
  var s = r.toStringAsFixed(r >= 1 ? 4 : 6).replaceFirst(RegExp(r'0+$'), '');
  if (s.endsWith('.')) return '${s}00';
  return s.split('.')[1].length == 1 ? '${s}0' : s;
}

/// "USD 12.00" (no decimals for yen, won, rupiah and dong).
String formatOriginal(String code, double amount) =>
    '$code ${amount.toStringAsFixed(const {'JPY', 'KRW', 'IDR', 'VND'}.contains(code) ? 0 : 2)}';

/// RM for [original] at [rate], to the sen.
double toRinggit(double original, double rate) => double.parse((original * rate).toStringAsFixed(2));

/// "Original: USD 12.00, rate 4.45, RM 53.40"
String currencyLine(String code, double original, double rate) =>
    'Original: ${formatOriginal(code, original)}, rate ${formatRate(rate)}, RM ${toRinggit(original, rate).toStringAsFixed(2)}';

/// "2026-12-07": a calendar day as text (the rate's date, stored as written so no time zone can move it).
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The day in "2026-12-07", or null for anything else.
DateTime? parseIsoDay(Object? v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch((v ?? '').toString().trim());
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// The rate per RM from an RM amount and the original amount (editing the RM total directly), or null.
double? rateFrom(double ringgit, double original) => original > 0 && ringgit > 0 ? ringgit / original : null;
