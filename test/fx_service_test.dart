// Exchange rates: BNM first then the blended rate, weekends, MYR never fetched, the phone cache (forever for a past day, 12 hours for today), timeouts and offline falling back to the cache, and the new optional fields.
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/currency.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/fx_service.dart';

/// A fake rate service: answers from [rates] (path + query → (status, body)), records every request.
class FakeApi {
  final Map<String, (int, String)> rates;
  final calls = <Uri>[];
  bool offline = false;
  Duration delay = Duration.zero;
  FakeApi(this.rates);

  Future<(int, String)> call(Uri uri) async {
    calls.add(uri);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (offline) throw const SocketException('no network');
    return rates['${uri.path}?${uri.query}'] ?? (404, '{"status":404,"message":"not found"}');
  }
}

String _body(String code, String date, double rate) => '{"date":"$date","base":"$code","quote":"MYR","rate":$rate}';

void main() {
  var now = DateTime(2026, 12, 8, 10);
  late DeviceStore store;
  late FakeApi api;
  FxService svc({Duration timeout = const Duration(seconds: 6)}) =>
      FxService(store: store, fetch: api.call, now: () => now, timeout: timeout);

  setUp(() {
    now = DateTime(2026, 12, 8, 10);
    store = DeviceStore.memory();
    api = FakeApi({
      '/v2/rate/USD/MYR?date=2026-12-08&providers=BNM': (200, _body('USD', '2026-12-08', 4.18)),
      '/v2/rate/USD/MYR?date=2026-12-06&providers=BNM': (200, _body('USD', '2026-12-04', 4.173)), // Saturday
      '/v2/rate/USD/MYR?date=2026-11-10&providers=BNM': (200, _body('USD', '2026-11-10', 4.30)),
      // BNM has no rate for this one: the blended rate is used.
      '/v2/rate/ISK/MYR?date=2026-12-08': (200, _body('ISK', '2026-12-08', 0.033)),
      // BNM's last rate is a month old: too stale, so blended.
      '/v2/rate/ARS/MYR?date=2026-12-08&providers=BNM': (200, _body('ARS', '2026-11-01', 0.005)),
      '/v2/rate/ARS/MYR?date=2026-12-08': (200, _body('ARS', '2026-12-08', 0.0042)),
    });
  });

  test('success: the BNM rate, its date and source; only the currency and the date are sent', () async {
    final r = await svc().getRate('USD', DateTime(2026, 12, 8, 15));
    expect(r, FxRate(4.18, DateTime(2026, 12, 8), FxService.bnm));
    expect(r!.sourceName, 'BNM');
    expect(api.calls.single.toString(), 'https://api.frankfurter.dev/v2/rate/USD/MYR?date=2026-12-08&providers=BNM');
  });

  test('weekend: the nearest earlier published rate', () async {
    final r = await svc().getRate('USD', DateTime(2026, 12, 6));
    expect(r!.date, DateTime(2026, 12, 4));
    expect(r.rate, 4.173);
  });

  test('BNM without the currency, or only a stale BNM rate: the blended rate', () async {
    final isk = await svc().getRate('ISK', now);
    expect(isk, FxRate(0.033, DateTime(2026, 12, 8), FxService.blended));
    expect(isk!.sourceName, 'Market rate');
    expect((await svc().getRate('ARS', now))!.source, FxService.blended);
  });

  test('MYR is never fetched; an odd code is null without a request; a future date asks for today', () async {
    expect((await svc().getRate('MYR', now))!.rate, 1);
    expect(await svc().getRate('U\$D', now), isNull);
    expect(api.calls, isEmpty);
    await svc().getRate('USD', DateTime(2027, 1, 1));
    expect(api.calls.single.queryParameters['date'], '2026-12-08');
  });

  test('a past day is cached forever', () async {
    await svc().getRate('USD', DateTime(2026, 11, 10));
    now = DateTime(2027, 6, 1);
    api.offline = true;
    expect((await svc().getRate('USD', DateTime(2026, 11, 10)))!.rate, 4.30);
    expect(api.calls, hasLength(1), reason: 'no second request');
  });

  test("today's rate is cached for 12 hours, then fetched again", () async {
    await svc().getRate('USD', now);
    now = now.add(const Duration(hours: 11));
    await svc().getRate('USD', now);
    expect(api.calls, hasLength(1));
    now = DateTime(2026, 12, 8, 23); // 13 hours later, still the same day
    api.rates['/v2/rate/USD/MYR?date=2026-12-08&providers=BNM'] = (200, _body('USD', '2026-12-08', 4.19));
    expect((await svc().getRate('USD', now))!.rate, 4.19);
    expect(api.calls, hasLength(2));
  });

  test('timeout: the cached rate for that day, even when it is out of date', () async {
    await svc().getRate('USD', now);
    now = DateTime(2026, 12, 8, 23);
    api.delay = const Duration(milliseconds: 200);
    final r = await svc(timeout: const Duration(milliseconds: 50)).getRate('USD', now);
    expect(r!.rate, 4.18);
  });

  test('offline on a day not cached: the newest cached rate for that currency', () async {
    await svc().getRate('USD', DateTime(2026, 11, 10));
    await svc().getRate('USD', DateTime(2026, 12, 6));
    api.offline = true;
    final r = await svc().getRate('USD', DateTime(2026, 12, 1));
    expect(r!.date, DateTime(2026, 12, 4), reason: 'the newest one, with its own date');
  });

  test('no cache and no network: null; a server error is treated the same', () async {
    api.offline = true;
    expect(await svc().getRate('USD', now), isNull);
    api.offline = false;
    api.rates['/v2/rate/USD/MYR?date=2026-12-08&providers=BNM'] = (503, 'down');
    expect(await svc().getRate('USD', now), isNull);
    api.rates['/v2/rate/USD/MYR?date=2026-12-08&providers=BNM'] = (200, '<html>');
    expect(await svc().getRate('USD', now), isNull);
  });

  group('the amounts', () {
    test('RM from the original and the rate, and the rate from an RM amount typed in', () {
      expect(toRinggit(12, 4.42), 53.04);
      expect(rateFrom(53.04, 12), closeTo(4.42, 1e-9));
      expect(toRinggit(12, rateFrom(50, 12)!), 50, reason: 'typing RM 50 gives a rate that gives back RM 50');
      expect(rateFrom(50, 0), isNull);
      expect(rateFrom(0, 12), isNull);
    });

    test('rate date and source are stored for another currency only, and read back', () {
      final t = Txn(
          store: 'Shop',
          amount: 53.04,
          date: DateTime(2026, 12, 8),
          category: 'Food',
          currency: 'USD',
          originalAmount: 12,
          fxRate: 4.42,
          fxRateDate: DateTime(2026, 12, 4),
          fxRateSource: 'BNM');
      final m = t.toMap();
      expect(m['fxRateDate'], '2026-12-04');
      expect(m['fxRateSource'], 'BNM');
      final back = Txn.fromMap('x', m);
      expect(back.fxRateDate, DateTime(2026, 12, 4));
      expect(back.fxRateSource, 'BNM');
      final rm = Txn(store: 'Shop', amount: 5, date: DateTime(2026, 12, 8), category: 'Food').toMap();
      expect(rm.containsKey('fxRateDate'), isFalse);
      expect(rm.containsKey('fxRateSource'), isFalse);
    });

    test('an old foreign receipt without the new fields reads with safe defaults', () {
      final t = Txn.fromMap('x', {
        'store': 'Shop',
        'amount': 53.4,
        'date': Timestamp.fromDate(DateTime(2026, 10, 1)),
        'currency': 'USD',
        'originalAmount': 12,
        'fxRate': 4.45,
      });
      expect(t.fxRateDate, isNull);
      expect(t.fxRateSource, '');
      expect(t.amount, 53.4);
    });
  });
}
