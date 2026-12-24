// Currency converter: the maths and rounding, the cross rate and its source, the swap, recent currencies (max 5, no repeats), the picker, offline with and without a cached rate, Add as expense, and the budget ring opening budgets.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/converter.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/converter/converter_page.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/fx_service.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/budget_card.dart';

String _body(String code, String date, double rate) => '{"date":"$date","base":"$code","quote":"MYR","rate":$rate}';

/// Answers every currency from [rates] (RM per unit), dated [date], from BNM; or throws when [offline].
class FakeApi {
  final Map<String, double> rates;
  bool offline = false;
  int calls = 0;
  String date = '2026-12-07';
  FakeApi(this.rates);

  Future<(int, String)> call(Uri uri) async {
    calls++;
    if (offline) throw const SocketException('no network');
    final code = uri.pathSegments[2];
    final r = rates[code];
    if (r == null || uri.queryParameters['providers'] != 'BNM') return (404, '{}');
    return (200, _body(code, date, r));
  }
}

FxLookup _l(double rate, {String source = 'BNM', FxOrigin origin = FxOrigin.fresh, DateTime? date}) =>
    FxLookup(FxRate(rate, date ?? DateTime(2026, 12, 7), source), origin, DateTime(2026, 12, 8, 9));

void main() {
  group('maths', () {
    test('2 decimals, large and tiny amounts, zero and empty input', () {
      expect(convertAmount(100, 4.42), 442.0);
      expect(convertAmount(12.34, 4.4271), 54.63);
      expect(convertAmount(0.005, 1), 0.01, reason: 'half a sen rounds up');
      expect(convertAmount(1000000, 0.00016), 160.0);
      expect(convertAmount(1, 0.00016), 0.0);
      expect(convertAmount(99999999.99, 4.42), 441999999.96);
      expect(convertAmount(0, 4.42), 0);
      expect(parseAmountInput(''), isNull);
      expect(parseAmountInput('  '), isNull);
      expect(parseAmountInput('abc'), isNull);
      expect(parseAmountInput('-5'), isNull);
      expect(parseAmountInput('1,250.50'), 1250.5);
      expect(parseAmountInput('0'), 0);
      expect(isAmountInput('12.34'), isTrue);
      expect(isAmountInput('12.345'), isFalse, reason: 'up to 2 decimals');
      expect(isAmountInput(''), isTrue);
      expect(isAmountInput('1.2.3'), isFalse);
    });

    test('the cross rate goes through RM, with the older date and one source', () {
      final usdSgd = ConverterQuote.of('USD', _l(4.42), 'SGD', _l(3.40, date: DateTime(2026, 12, 4)))!;
      expect(usdSgd.rate, closeTo(1.3, 1e-9));
      expect(usdSgd.date, DateTime(2026, 12, 4));
      expect(usdSgd.sourceLabel, 'BNM, 4 Dec 2026');
      final mixed = ConverterQuote.of('USD', _l(4.42), 'ISK', _l(0.033, source: 'Blended', origin: FxOrigin.offline))!;
      expect(mixed.sourceLabel, startsWith('Market rate'));
      expect(mixed.origin, FxOrigin.offline, reason: 'the less fresh side');
      final toRm = ConverterQuote.of('USD', _l(4.42, origin: FxOrigin.cache), 'MYR', _l(1))!;
      expect(rateLine(toRm.from, toRm.to, toRm.rate), '1 USD = RM 4.42');
      expect(toRm.origin, FxOrigin.cache, reason: 'RM itself is never fetched, so it does not count');
      expect(toRm.expenseCurrency, 'USD');
      expect(ConverterQuote.of('MYR', _l(1), 'JPY', _l(0.029))!.expenseCurrency, 'JPY');
      expect(ConverterQuote.of('MYR', _l(1), 'MYR', _l(1))!.expenseCurrency, isNull);
      expect(ConverterQuote.of('USD', const FxLookup(null, FxOrigin.none, null), 'MYR', _l(1)), isNull);
    });

    test('read aloud: "100 US dollars is 442 ringgit"', () {
      expect(spokenResult('USD', 100, 'MYR', 442), '100 US dollars is 442 ringgit');
      expect(spokenResult('MYR', 1, 'JPY', 34.48), '1 ringgit is 34.48 Japanese yen');
      expect(spokenResult('EUR', 1, 'MYR', 4.85), '1 Euro is 4.85 ringgit');
    });

    test('recent currencies: newest first, max 5, no repeats', () {
      var r = <String>[];
      for (final c in ['USD', 'SGD', 'EUR', 'GBP', 'JPY', 'THB']) {
        r = addRecent(r, c);
      }
      expect(r, ['THB', 'JPY', 'GBP', 'EUR', 'SGD']);
      expect(addRecent(r, 'EUR'), ['EUR', 'THB', 'JPY', 'GBP', 'SGD']);
    });

    test('picker groups: Recent, Popular, All (MYR always there); search by code or name', () {
      final g = converterPickerGroups('', ['JPY']);
      expect(g.map((e) => e.$1), ['Recent', 'Popular', 'All currencies']);
      expect(g[0].$2, ['JPY']);
      expect(g[1].$2, kPopularCurrencies);
      expect(g[2].$2, contains('MYR'));
      expect(converterPickerGroups('', const []).first.$1, 'Popular');
      expect(converterPickerGroups('yen', const []).single.$2, ['JPY']);
      expect(converterPickerGroups('sg', const []).single.$2, ['SGD']);
      expect(converterPickerGroups('ringgit', const []).single.$2, ['MYR']);
      expect(converterPickerGroups('zzz', const []).single.$2, isEmpty);
    });
  });

  group('screen', () {
    late DeviceStore store;
    late FakeApi api;
    late FxService fx;
    Txn? added;
    setUp(() {
      store = DeviceStore.memory();
      api = FakeApi({'USD': 4.42, 'SGD': 3.40, 'JPY': 0.029});
      fx = FxService(store: store, fetch: api.call, timeout: const Duration(milliseconds: 200));
      added = null;
    });

    Widget app({Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
          theme: keihiTheme(KeihiColors.yellow, b),
          builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c).copyWith(
                  size: const Size(360, 780), disableAnimations: true, textScaler: TextScaler.linear(scale)),
              child: child!),
          home: ConverterPage(fx: fx, store: store, onAddExpense: (_, d) => added = d),
        );

    Future<void> pumpApp(WidgetTester t, {Brightness b = Brightness.light, double scale = 1}) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(b: b, scale: scale));
    }

    Future<void> type(WidgetTester t, String s) async {
      await t.enterText(find.byType(TextField), s);
      await t.pump(ConverterPage.typingDelay + const Duration(milliseconds: 50));
    }

    testWidgets('USD to MYR first; typing converts after a short pause; source and date; read aloud', (t) async {
      final handle = t.ensureSemantics();
      await pumpApp(t);
      await t.pumpAndSettle();
      expect(find.text('Currency converter'), findsWidgets);
      expect(find.text('1 USD = RM 4.42'), findsOneWidget);
      expect(find.text('BNM, 7 Dec 2026'), findsOneWidget);
      await t.enterText(find.byType(TextField), '100');
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('442.00'), findsNothing, reason: 'debounced');
      await t.pump(ConverterPage.typingDelay);
      expect(find.text('442.00'), findsOneWidget);
      expect(find.bySemanticsLabel('100 US dollars is 442 ringgit'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('swap: the currencies change places and the pair is remembered', (t) async {
      await pumpApp(t);
      await t.pumpAndSettle();
      await type(t, '100');
      await t.tap(find.byTooltip('Swap currencies'));
      await t.pumpAndSettle();
      await t.pump(ConverterPage.typingDelay);
      expect(find.text('1 RM = USD 0.226244'), findsOneWidget);
      expect(find.text('22.62'), findsOneWidget);
      expect(await store.get<List<dynamic>>(kConverterPairKey), ['MYR', 'USD']);
    });

    testWidgets('picking a currency from the sheet: search, recent saved on the phone', (t) async {
      await pumpApp(t);
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel(RegExp('^From currency')));
      await t.pumpAndSettle();
      expect(find.text('POPULAR'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Search currency or code'), 'singapore');
      await t.pumpAndSettle();
      await t.tap(find.text('Singapore dollar'));
      await t.pumpAndSettle();
      expect(find.text('1 SGD = RM 3.40'), findsOneWidget);
      expect(await store.get<List<dynamic>>(kConverterRecentKey), ['SGD']);
      expect(await store.get<List<dynamic>>(kConverterPairKey), ['SGD', 'MYR']);
    });

    testWidgets('the last pair is used next time', (t) async {
      await store.set(kConverterPairKey, ['JPY', 'MYR']);
      await pumpApp(t);
      await t.pumpAndSettle();
      expect(find.text('1 JPY = RM 0.029'), findsOneWidget);
    });

    testWidgets('offline with a cached rate: says so and still converts', (t) async {
      await fx.lookup('USD', DateTime(2026, 12, 4)); // an older day in the cache
      api.offline = true;
      await pumpApp(t);
      await t.pumpAndSettle();
      expect(find.text('1 USD = RM 4.42'), findsOneWidget);
      expect(find.textContaining('Offline. Using the rate from 7 Dec 2026'), findsOneWidget);
      await type(t, '10');
      expect(find.text('44.20'), findsOneWidget);
    });

    testWidgets('offline without a cached rate: the mascot and a friendly line, typing still works', (t) async {
      api.offline = true;
      await pumpApp(t);
      await t.pumpAndSettle();
      expect(find.text('Connect to the internet to get a rate'), findsOneWidget);
      await type(t, '10');
      expect(t.takeException(), isNull);
      expect(find.widgetWithText(FilledButton, 'Add as expense'), findsOneWidget);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add as expense')).onPressed, isNull);
      api.offline = false;
      await t.ensureVisible(find.text('Try again'));
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      await t.pump(ConverterPage.typingDelay);
      expect(find.text('44.20'), findsOneWidget);
    });

    testWidgets('Add as expense: the foreign side, its amount, the exact rate with source and date, RM amount', (t) async {
      await pumpApp(t);
      await t.pumpAndSettle();
      await type(t, '12');
      await t.ensureVisible(find.text('Add as expense'));
      await t.tap(find.text('Add as expense'));
      await t.pump();
      expect(added, isNotNull);
      expect(added!.currency, 'USD');
      expect(added!.originalAmount, 12);
      expect(added!.fxRate, 4.42);
      expect(added!.fxRateSource, 'BNM');
      expect(added!.fxRateDate, DateTime(2026, 12, 7));
      expect(added!.amount, 53.04);
      expect(MonthStats([added!], DateTime(added!.date.year, added!.date.month), added!.date).total, 53.04,
          reason: 'only the RM amount counts');
    });

    testWidgets('Reset clears the amount', (t) async {
      await pumpApp(t);
      await t.pumpAndSettle();
      await type(t, '12');
      await t.ensureVisible(find.text('Reset'));
      await t.tap(find.text('Reset'));
      await t.pump();
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
    });

    for (final b in Brightness.values) {
      testWidgets('largest text, ${b.name}: no overflow; buttons 48 dp', (t) async {
        await pumpApp(t, b: b, scale: 2);
        await t.pumpAndSettle();
        await type(t, '1234.56');
        expect(t.takeException(), isNull);
        for (final s in ['Add as expense', 'Copy result', 'Reset']) {
          expect(t.getSize(find.ancestor(of: find.text(s), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))).height,
              greaterThanOrEqualTo(48));
        }
        expect(t.getSize(find.byTooltip('Swap currencies')).height, greaterThanOrEqualTo(48));
      });
    }
  });

  testWidgets('the budget ring and the budget line open budgets; the rest of the card opens the transactions', (t) async {
    var budgets = 0, transactions = 0;
    for (final scale in [1.0, 2.0]) {
      await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: BudgetCard(
                  st: MonthStats([Txn(store: 'A', amount: 40, date: DateTime(2026, 12, 2), category: 'Food')],
                      DateTime(2026, 12), DateTime(2026, 12, 8)),
                  budget: 100,
                  onSetBudget: () {},
                  onBudget: () => budgets++,
                  onTap: () => transactions++),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    await t.tap(find.bySemanticsLabel(RegExp('^Budget used')));
    await t.tap(find.bySemanticsLabel('RM 60.00 left of RM 100.00 budget'));
    await t.tap(find.text('Total spent this month'));
    expect((budgets, transactions), (2, 1));
  });
}
