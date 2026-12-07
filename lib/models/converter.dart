// The currency converter's maths and words: parsing the typed amount, the cross rate between any two currencies via RM, rounding to 2 decimals, the rate line, the spoken result and the recent-currency list.
import '../services/fx_service.dart';
import 'currency.dart';

/// Offered right after Recent in the currency picker.
const kPopularCurrencies = ['USD', 'SGD', 'EUR', 'GBP', 'JPY', 'THB', 'IDR', 'CNY', 'AUD', 'KRW', 'INR', 'HKD'];

/// How many recently used currencies are remembered (on the phone only).
const kMaxRecentCurrencies = 5;

/// [code] first, without a repeat, at most [kMaxRecentCurrencies].
List<String> addRecent(List<String> recent, String code) =>
    [code, ...recent.where((c) => c != code)].take(kMaxRecentCurrencies).toList();

/// The typed amount ("1,250.5" or "100"), or null when empty or not a number. Negative amounts are not offered.
double? parseAmountInput(String text) {
  final t = text.replaceAll(',', '').trim();
  if (t.isEmpty) return null;
  final v = double.tryParse(t);
  return v == null || v < 0 || v.isNaN || v.isInfinite ? null : v;
}

/// Keeps what is typed to a number with at most 2 decimals (for the input formatter).
bool isAmountInput(String text) => RegExp(r'^\d*([.]\d{0,2})?$').hasMatch(text.replaceAll(',', ''));

/// [amount] at [rate], rounded to the cent (half away from zero, as on a receipt).
double convertAmount(double amount, double rate) => (amount * rate * 100).roundToDouble() / 100;

/// "RM" for ringgit, the code otherwise.
String currencyMark(String code) => code == kHomeCurrency ? 'RM' : code;

/// "RM 442.00", "USD 100.00", "JPY 1500" (no decimals for yen, won, rupiah and dong).
String formatIn(String code, double amount) =>
    code == kHomeCurrency ? 'RM ${amount.toStringAsFixed(2)}' : formatOriginal(code, amount);

/// "1 USD = RM 4.42", "1 USD = SGD 1.2913".
String rateLine(String from, String to, double rate) => '1 ${currencyMark(from)} = ${currencyMark(to)} ${formatRate(rate)}';

/// "US dollars", "ringgit", "yen": the currency's name for a spoken amount.
String spokenName(String code, double amount) {
  if (code == kHomeCurrency) return 'ringgit';
  final name = kCurrencies[code]?.name ?? code;
  const same = {'yen', 'won', 'baht', 'rupiah', 'dong', 'yuan', 'ringgit'};
  if (amount == 1 || same.contains(name.split(' ').last)) return name;
  return '${name}s';
}

/// "100", "442.5": an amount for reading aloud.
String spokenNumber(double v) {
  final s = v.toStringAsFixed(2);
  if (s.endsWith('.00')) return s.substring(0, s.length - 3);
  return s.endsWith('0') ? s.substring(0, s.length - 1) : s;
}

/// "100 US dollars is 442 ringgit".
String spokenResult(String from, double amount, String to, double result) =>
    '${spokenNumber(amount)} ${spokenName(from, amount)} is ${spokenNumber(result)} ${spokenName(to, result)}';

/// The rate between [from] and [to], worked out from both RM rates, with the older date, one source and how fresh it
/// is (the less fresh of the two).
class ConverterQuote {
  final String from, to;
  final double rate; // 1 [from] in [to]
  final FxRate fromRm, toRm; // RM per 1 unit of each
  final DateTime date;
  final String source;
  final FxOrigin origin;
  final DateTime? fetchedAt;
  const ConverterQuote._(
      this.from, this.to, this.rate, this.fromRm, this.toRm, this.date, this.source, this.origin, this.fetchedAt);

  /// Null when either side has no rate.
  static ConverterQuote? of(String from, FxLookup a, String to, FxLookup b) {
    final ra = a.rate, rb = b.rate;
    if (ra == null || rb == null || rb.rate <= 0) return null;
    final sides = [if (from != kHomeCurrency) (ra, a), if (to != kHomeCurrency) (rb, b)];
    if (sides.isEmpty) return ConverterQuote._(from, to, 1, ra, rb, ra.date, FxService.bnm, FxOrigin.fresh, a.fetchedAt);
    final date = sides.map((s) => s.$1.date).reduce((x, y) => x.isBefore(y) ? x : y);
    final source = sides.every((s) => s.$1.source == FxService.bnm) ? FxService.bnm : FxService.blended;
    final origin = sides.map((s) => s.$2.origin).reduce((x, y) => x.index >= y.index ? x : y);
    final times = [for (final s in sides) ?s.$2.fetchedAt];
    final at = times.isEmpty ? null : times.reduce((x, y) => x.isBefore(y) ? x : y);
    return ConverterQuote._(from, to, ra.rate / rb.rate, ra, rb, date, source, origin, at);
  }

  /// "BNM, 7 Dec 2026" / "Market rate, 7 Dec 2026".
  String get sourceLabel => rateSourceLabel(source, date);

  /// The side to save as an expense in another currency: [from] unless it is RM, then [to]; null when both are RM.
  String? get expenseCurrency => from != kHomeCurrency ? from : (to != kHomeCurrency ? to : null);
}
