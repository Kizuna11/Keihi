// Exchange rates for receipts in another currency from the free public Frankfurter API (no key): Bank Negara Malaysia rates first, the blended rate as a fallback, cached on the phone.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../models/currency.dart';
import '../utils/format.dart';
import 'device_store.dart';

/// A rate: RM per 1 unit of the currency, the day it applies to (the nearest published day on or before the one
/// asked for) and where it came from ([FxService.bnm] or [FxService.blended]).
class FxRate {
  final double rate;
  final DateTime date;
  final String source;
  const FxRate(this.rate, this.date, this.source);

  /// "BNM, 7 Dec 2026" style label parts: the source's name.
  String get sourceName => source == FxService.bnm ? 'BNM' : 'Market rate';

  Map<String, dynamic> toJson(DateTime fetchedAt) =>
      {'rate': rate, 'date': isoDay(date), 'source': source, 'fetchedAt': fetchedAt.millisecondsSinceEpoch};

  static FxRate? fromJson(Object? j) {
    if (j is! Map) return null;
    final r = j['rate'], d = parseIsoDay(j['date']), s = j['source'];
    if (r is! num || r <= 0 || d == null || s is! String) return null;
    return FxRate(r.toDouble(), d, s);
  }

  @override
  bool operator ==(Object other) =>
      other is FxRate && other.rate == rate && other.date == date && other.source == source;
  @override
  int get hashCode => Object.hash(rate, date, source);
  @override
  String toString() => 'FxRate($rate, ${isoDay(date)}, $source)';
}

/// Where a saved or fetched rate came from, for people: "BNM, 7 Dec 2026", "Market rate, 7 Dec 2026", "Rate you
/// entered", or "Saved rate" (saved before rates were fetched).
String rateSourceLabel(String source, DateTime? date) => switch (source) {
      FxService.bnm || FxService.blended =>
        '${source == FxService.bnm ? 'BNM' : 'Market rate'}${date != null ? ', ${formatDay(date)}' : ''}',
      FxService.typed => 'Rate you entered',
      _ => 'Saved rate',
    };

/// Where a looked-up rate came from: just fetched, still fresh in the phone's cache, an older cached rate because
/// the internet could not be reached, or none at all.
enum FxOrigin { fresh, cache, offline, none }

class FxLookup {
  final FxRate? rate;
  final FxOrigin origin;
  final DateTime? fetchedAt; // when it was fetched (for "Last updated")
  const FxLookup(this.rate, this.origin, this.fetchedAt);
}

/// One GET: the status code and the body. Swapped for a fake in tests.
typedef FxFetch = Future<(int, String)> Function(Uri uri);

Future<(int, String)> _httpGet(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final res = await req.close();
    return (res.statusCode, await res.transform(utf8.decoder).join());
  } finally {
    client.close(force: true);
  }
}

class FxService {
  /// Only the currency code and a date are sent; nothing about the user or the receipt.
  static const base = 'https://api.frankfurter.dev/v2';
  static const bnm = 'BNM', blended = 'Blended';

  /// fxRateSource of a rate the user typed (or worked out from the RM amount they typed).
  static const typed = 'Typed';

  /// Today's rate is fetched again after this long; a past day's rate never changes.
  static const todayTtl = Duration(hours: 12);

  /// A BNM rate older than this before the asked-for day is not used (BNM has stopped publishing that currency);
  /// the blended rate is tried instead.
  static const bnmMaxAge = Duration(days: 7);

  final DeviceStore? store; // null: the phone's DeviceStore
  final FxFetch _fetch;
  final DateTime Function() _now;
  final Duration timeout;
  FxService({this.store, FxFetch? fetch, DateTime Function()? now, this.timeout = const Duration(seconds: 6)})
      : _fetch = fetch ?? _httpGet,
        _now = now ?? DateTime.now;

  /// The app's service; tests put a fake one here.
  static FxService instance = FxService();
  DeviceStore get _device => store ?? DeviceStore.instance;

  static String _key(String code, DateTime day) => 'fx:$code:${isoDay(day)}';
  static String _latestKey(String code) => 'fx:$code:latest';

  /// RM per 1 [currency] for a receipt dated [date], or null when there is no rate (offline with nothing cached,
  /// or an unknown code). Never asks the internet for MYR. Never throws.
  Future<FxRate?> getRate(String currency, DateTime date) async => (await lookup(currency, date)).rate;

  /// [getRate] with where the rate came from (the converter says "Last updated" or "Offline"). [refresh] asks the
  /// internet even when today's rate is still in the cache.
  Future<FxLookup> lookup(String currency, DateTime date, {bool refresh = false}) async {
    final code = currency.trim().toUpperCase();
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    var day = DateTime(date.year, date.month, date.day);
    if (day.isAfter(today)) day = today; // no rates for the future
    if (code == kHomeCurrency) return FxLookup(FxRate(1, day, bnm), FxOrigin.fresh, now);
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) return const FxLookup(null, FxOrigin.none, null);

    final isToday = day == today;
    final cached = await _cached(code, day);
    if (cached != null && !refresh && (!isToday || now.difference(cached.$2) < todayTtl)) {
      return FxLookup(cached.$1, FxOrigin.cache, cached.$2);
    }

    try {
      final fresh = await _download(code, day).timeout(timeout);
      if (fresh != null) {
        await _save(code, day, fresh, now);
        return FxLookup(fresh, FxOrigin.fresh, now);
      }
    } catch (_) {
      // Offline, a timeout or a bad answer: fall back to the cache below.
    }
    if (cached != null) return FxLookup(cached.$1, FxOrigin.offline, cached.$2);
    final latest = await _device.get<Map<String, dynamic>>(_latestKey(code));
    final r = FxRate.fromJson(latest);
    final at = latest?['fetchedAt'];
    return r == null
        ? const FxLookup(null, FxOrigin.none, null)
        : FxLookup(r, FxOrigin.offline, at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null);
  }

  /// BNM first; the blended rate when BNM has none for that currency or day.
  Future<FxRate?> _download(String code, DateTime day) async {
    final fromBnm = await _one(code, day, providers: bnm);
    if (fromBnm != null && day.difference(fromBnm.date) <= bnmMaxAge) return fromBnm;
    return await _one(code, day) ?? fromBnm;
  }

  /// /v2/rate/USD/MYR?date=2026-12-06&providers=BNM → {"date":"2026-12-04","base":"USD","quote":"MYR","rate":4.173}.
  /// A weekend or holiday gives the nearest earlier published day. Null on 404 (no rate) or 422 (unknown code);
  /// other failures throw, so the caller falls back to the cache.
  Future<FxRate?> _one(String code, DateTime day, {String? providers}) async {
    final uri = Uri.parse('$base/rate/$code/$kHomeCurrency')
        .replace(queryParameters: {'date': isoDay(day), 'providers': ?providers});
    final (status, body) = await _fetch(uri);
    if (status == 404 || status == 422) return null;
    if (status != 200) throw HttpException('rate service answered $status', uri: uri);
    final j = jsonDecode(body);
    if (j is! Map || j['quote'] != kHomeCurrency || j['base'] != code) throw const FormatException('unexpected rate');
    final rate = j['rate'], d = parseIsoDay(j['date']);
    if (rate is! num || rate <= 0 || d == null) throw const FormatException('unexpected rate');
    return FxRate(rate.toDouble(), d, providers == bnm ? bnm : blended);
  }

  Future<(FxRate, DateTime)?> _cached(String code, DateTime day) async {
    final j = await _device.get<Map<String, dynamic>>(_key(code, day));
    final r = FxRate.fromJson(j);
    final at = j?['fetchedAt'];
    if (r == null || at is! int) return null;
    return (r, DateTime.fromMillisecondsSinceEpoch(at));
  }

  Future<void> _save(String code, DateTime day, FxRate r, DateTime now) async {
    await _device.set(_key(code, day), r.toJson(now));
    // The newest rate per currency, for when the phone is offline on a day not cached yet.
    final latest = FxRate.fromJson(await _device.get<Map<String, dynamic>>(_latestKey(code)));
    if (latest == null || !r.date.isBefore(latest.date)) await _device.set(_latestKey(code), r.toJson(now));
  }
}
