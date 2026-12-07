// Tests for receipts in other currencies: old receipts total as before, a USD receipt counts only its RM amount, the optional fields, the AI code, tax relief in RM, the PDF cell and the review panel.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/currency.dart';
import 'package:keihi/models/month_stats.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/currency_fields.dart';
import 'package:keihi/services/relief_summary.dart';
import 'package:keihi/theme/keihi_theme.dart';

Map<String, dynamic> _old(double amount, int day) => {
      'store': 'Tesco',
      'amount': amount,
      'date': Timestamp.fromDate(DateTime(2026, 12, day)),
      'category': 'Groceries',
    };

final _usd = Txn(
  store: 'Amazon',
  amount: 53.40,
  date: DateTime(2026, 12, 3),
  category: 'Shopping',
  currency: 'USD',
  originalAmount: 12,
  fxRate: 4.45,
  items: const [TxnItem(name: 'E-book', price: 12, relief: 'Lifestyle')],
);

void main() {
  test('old receipts without the new fields: MYR, and the month total is the same as before', () {
    final old = [Txn.fromMap('a', _old(20.5, 1)), Txn.fromMap('b', _old(9.5, 2))];
    for (final t in old) {
      expect(t.currency, 'MYR');
      expect(t.originalAmount, isNull);
      expect(t.fxRate, isNull);
      expect(t.isForeign, isFalse);
      expect(t.toMap().keys, isNot(contains('currency')), reason: 'an RM receipt is written exactly as before');
    }
    expect(MonthStats(old, DateTime(2026, 12), DateTime(2026, 12, 8)).total, 30);
  });

  test('a USD receipt adds only its RM amount to the totals', () {
    final all = [Txn.fromMap('a', _old(20.5, 1)), _usd];
    final st = MonthStats(all, DateTime(2026, 12), DateTime(2026, 12, 8));
    expect(st.total, closeTo(73.90, 0.001));
    expect(st.byCat['Shopping'], closeTo(53.40, 0.001));
  });

  test('stored and read back: currency, original amount and rate', () {
    final m = _usd.toMap();
    expect(m['amount'], 53.40);
    expect(m['currency'], 'USD');
    expect(m['originalAmount'], 12);
    expect(m['fxRate'], 4.45);
    final back = Txn.fromMap('x', {...m, 'date': Timestamp.fromDate(_usd.date)});
    expect(back.isForeign, isTrue);
    expect(back.currency, 'USD');
    expect(back.originalAmount, 12);
    expect(back.fxRate, 4.45);
    expect(back.withId('y').fxRate, 4.45);
  });

  test("the AI's currency code: ISO codes kept, RM and anything odd read as MYR", () {
    expect(currencyOf('usd'), 'USD');
    expect(currencyOf(' SGD '), 'SGD');
    for (final v in [null, '', 'RM', 'rm', 'MYR', 'US\$', 'dollars', 12]) {
      expect(currencyOf(v), 'MYR', reason: '$v');
    }
  });

  test('the line on the review screen, rates and rounding', () {
    expect(currencyLine('USD', 12, 4.45), 'Original: USD 12.00, rate 4.45, RM 53.40');
    expect(formatRate(4.45), '4.45');
    expect(formatRate(4.4512), '4.4512');
    expect(formatRate(1), '1.00');
    expect(formatRate(0.029), '0.029');
    expect(formatOriginal('JPY', 1500), 'JPY 1500');
    expect(toRinggit(1500, 0.029), 43.5);
  });

  test('tax relief from a USD receipt counts in RM; the PDF shows what was paid', () {
    expect(_usd.reliefTotal, 53.40);
    expect(_usd.rmOf(_usd.items.single), 53.40);
    expect(paidInText(_usd, _usd.items.single), 'USD 12.00 at 4.45');
    final rm = Txn.fromMap('a', {
      ..._old(30, 1),
      'items': [
        {'name': 'Book', 'price': 30, 'relief': 'Lifestyle'}
      ]
    });
    expect(rm.reliefTotal, 30);
    expect(paidInText(rm, rm.items.single), 'RM');
    final fetched = Txn(
        store: 'Amazon',
        amount: 53.04,
        date: DateTime(2026, 12, 7),
        category: 'Shopping',
        currency: 'USD',
        originalAmount: 12,
        fxRate: 4.42,
        fxRateDate: DateTime(2026, 12, 7),
        fxRateSource: 'BNM',
        items: const [TxnItem(name: 'E-book', price: 12, relief: 'Lifestyle')]);
    expect(paidInText(fetched, fetched.items.single), 'USD 12.00 at 4.42 (BNM, 7 Dec 2026)');
  });

  test('a USD receipt adds only its RM amount to the month, the categories and tax relief, next to old receipts', () {
    final old = Txn.fromMap('a', _old(10, 2));
    final usd = Txn(
        store: 'Amazon',
        amount: 53.04,
        date: DateTime(2026, 12, 7),
        category: 'Groceries',
        currency: 'USD',
        originalAmount: 12,
        fxRate: 4.42,
        fxRateDate: DateTime(2026, 12, 7),
        fxRateSource: 'BNM',
        items: const [TxnItem(name: 'Book', price: 12, relief: 'Lifestyle')]);
    final st = MonthStats([old, usd], DateTime(2026, 12), DateTime(2026, 12, 8));
    expect(st.total, 63.04);
    expect(st.byCat['Groceries'], 63.04);
    expect(usd.reliefTotal, 53.04, reason: 'not 12');
  });

  Widget panel(
          {String source = 'BNM',
          DateTime? date,
          bool loading = false,
          bool missing = false,
          bool filled = false,
          double scale = 1,
          Brightness b = Brightness.light,
          VoidCallback? onRetry,
          bool reduce = false}) =>
      MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, b),
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale), disableAnimations: reduce),
          child: Scaffold(
            body: SingleChildScrollView(
              child: CurrencyPanel(
                code: 'USD',
                original: TextEditingController(text: '12.00'),
                rate: TextEditingController(text: '4.42'),
                source: source,
                rateDate: date ?? DateTime(2026, 12, 7),
                loading: loading,
                missing: missing,
                filledLastTyped: filled,
                onChangeCurrency: () {},
                onRetry: onRetry ?? () {},
                onChanged: () {},
                onRateChanged: () {},
              ),
            ),
          ),
        ),
      );

  testWidgets('review panel: the original line, the source and date, and the card margin note', (t) async {
    await t.pumpWidget(panel());
    expect(find.text('Original: USD 12.00, rate 4.42, RM 53.04'), findsOneWidget);
    expect(find.text('BNM, 7 Dec 2026'), findsOneWidget);
    expect(find.text(CurrencyPanel.marginNote), findsOneWidget);
    await t.pumpWidget(panel(source: 'Blended'));
    await t.pumpAndSettle();
    expect(find.text('Market rate, 7 Dec 2026'), findsOneWidget);
    await t.pumpWidget(panel(source: 'Typed'));
    await t.pumpAndSettle();
    expect(find.text('Rate you entered'), findsOneWidget);
    expect(CurrencyPanel.sourceLabel('', null), 'Saved rate', reason: 'a rate saved before rates were fetched');
  });

  testWidgets('review panel: a skeleton chip while loading; offline asks for a rate with Try again', (t) async {
    await t.pumpWidget(panel(loading: true, reduce: true));
    expect(find.bySemanticsLabel('Getting the exchange rate'), findsOneWidget);
    expect(find.text('BNM, 7 Dec 2026'), findsNothing);
    var retried = 0;
    await t.pumpWidget(panel(missing: true, source: '', onRetry: () => retried++, reduce: true));
    await t.pump();
    expect(find.text('No rate available. Enter one'), findsOneWidget);
    await t.tap(find.text('Try again'));
    expect(retried, 1);
    await t.pumpWidget(panel(missing: true, filled: true, source: 'Typed', reduce: true));
    await t.pump();
    expect(find.textContaining('The rate you typed last time is filled in'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    testWidgets('review panel, ${b.name}, largest text: no overflow, 48 dp buttons', (t) async {
      for (final missing in [false, true]) {
        await t.pumpWidget(panel(scale: 2, b: b, missing: missing, reduce: true));
        await t.pump();
        expect(t.takeException(), isNull);
        for (final s in ['Change', if (missing) 'Try again']) {
          expect(t.getSize(find.widgetWithText(TextButton, s)).height, greaterThanOrEqualTo(48));
        }
      }
    });
  }
}
