// Receipts in other currencies: the codes Keihi offers and how the original amount and the rate are shown. `amount` always stays in RM.
import '../utils/format.dart';

const kHomeCurrency = 'MYR';

/// Code -> name. Rates are fetched for the receipt date (services/fx_service.dart) or typed by the user.
const kCurrencies = <String, ({String name})>{
  'MYR': (name: 'Malaysian ringgit'),
  'USD': (name: 'US dollar'),
  'SGD': (name: 'Singapore dollar'),
  'EUR': (name: 'Euro'),
  'GBP': (name: 'British pound'),
  'AUD': (name: 'Australian dollar'),
  'JPY': (name: 'Japanese yen'),
  'CNY': (name: 'Chinese yuan'),
  'HKD': (name: 'Hong Kong dollar'),
  'THB': (name: 'Thai baht'),
  'IDR': (name: 'Indonesian rupiah'),
  'KRW': (name: 'South Korean won'),
  'TWD': (name: 'New Taiwan dollar'),
  'INR': (name: 'Indian rupee'),
  'PHP': (name: 'Philippine peso'),
  'VND': (name: 'Vietnamese dong'),
  'BND': (name: 'Brunei dollar'),
  'AED': (name: 'UAE dirham'),
  'SAR': (name: 'Saudi riyal'),
};

/// A currency code from the AI or a stored document: three letters, upper case; 'RM' and anything else
/// unusable mean MYR.
String currencyOf(Object? v) {
  final c = (v ?? '').toString().trim().toUpperCase();
  if (c == 'RM' || !RegExp(r'^[A-Z]{3}$').hasMatch(c)) return kHomeCurrency;
  return c;
}

bool isForeign(String code) => code != kHomeCurrency;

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

/// An item price (stored in the receipt's original [currency]) as RM: converted at [rate] for a foreign
/// receipt, as it is for an RM one. With no rate the original is shown ("JPY 610"), never a wrong RM label.
String formatItemRm(double original, String currency, double? rate) {
  if (!isForeign(currency)) return formatMoney(original);
  if (rate == null || rate <= 0) return formatOriginal(currency, original);
  return formatMoney(toRinggit(original, rate));
}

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
