// Tests that item prices on a foreign receipt (stored in its own currency) show in RM at the receipt's rate.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/currency.dart';
import 'package:keihi/models/parsed_receipt.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/item_dialog.dart';
import 'package:keihi/screens/scan/review_sections.dart';
import 'package:keihi/services/receipt_validator.dart';

const _rate = 0.025806;

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

Widget _list(List<TxnItem> items, {String currency = kHomeCurrency, double? rate}) =>
    _wrap(ItemList(items: items, currency: currency, fxRate: rate, onEdit: (_) {}, onRemove: (_) {}));

void main() {
  group('formatItemRm', () {
    test('converts a foreign price, keeps an RM one, and never labels an unconverted price RM', () {
      expect(formatItemRm(610, 'JPY', _rate), 'RM 15.74');
      expect(formatItemRm(12.5, kHomeCurrency, null), 'RM 12.50');
      expect(formatItemRm(12.5, kHomeCurrency, 4.4), 'RM 12.50');
      expect(formatItemRm(610, 'JPY', null), 'JPY 610');
    });
  });

  group('ItemList', () {
    testWidgets('a JPY item shows RM at the rate with the original below', (t) async {
      await t.pumpWidget(_list(const [TxnItem(name: 'Onigiri set', price: 610)], currency: 'JPY', rate: _rate));
      expect(find.text('RM 15.74'), findsOneWidget);
      expect(find.text('JPY 610'), findsOneWidget);
      expect(find.text('Items add up to RM 15.74 (JPY 610)'), findsOneWidget);
      expect(find.textContaining('RM 610'), findsNothing);
    });

    testWidgets('an RM receipt looks as before', (t) async {
      await t.pumpWidget(_list(const [TxnItem(name: 'Milo', price: 5)]));
      expect(find.text('RM 5.00'), findsOneWidget);
      expect(find.text('Items add up to RM 5.00'), findsOneWidget);
      expect(find.textContaining('MYR'), findsNothing);
      expect(find.textContaining('('), findsNothing);
    });

    testWidgets('an item discount is converted the same way', (t) async {
      await t.pumpWidget(
          _list(const [TxnItem(name: 'Bento', price: 500, discount: 110)], currency: 'JPY', rate: _rate));
      expect(find.text('Discount -RM 2.84'), findsOneWidget); // 110 × 0.025806 = 2.838...
      expect(find.text('RM 15.74'), findsOneWidget); // the price before the discount, crossed out
      expect(find.text('RM 12.90'), findsOneWidget); // 500 × 0.025806 = 12.903
    });

    testWidgets('Items add up to converts the sum once, not the rounded lines', (t) async {
      // Each 10 JPY is RM 0.258 -> 0.26, so the lines add up to 0.78; the sum 30 JPY is RM 0.774 -> 0.77.
      const items = [TxnItem(name: 'A', price: 10), TxnItem(name: 'B', price: 10), TxnItem(name: 'C', price: 10)];
      expect(items.fold<double>(0, (a, i) => a + toRinggit(i.price, _rate)), closeTo(0.78, 1e-9));
      await t.pumpWidget(_list(items, currency: 'JPY', rate: _rate));
      expect(find.text('RM 0.26'), findsNWidgets(3));
      expect(find.text('Items add up to RM 0.77 (JPY 30)'), findsOneWidget);
    });

    testWidgets('a new rate updates the RM values', (t) async {
      const items = [TxnItem(name: 'Onigiri set', price: 610)];
      await t.pumpWidget(_list(items, currency: 'JPY', rate: _rate));
      await t.pumpWidget(_list(items, currency: 'JPY', rate: 0.03));
      expect(find.text('RM 18.30'), findsOneWidget);
      expect(find.text('RM 15.74'), findsNothing);
    });

    testWidgets('no rate yet: the original only, never an RM label on it', (t) async {
      await t.pumpWidget(_list(const [TxnItem(name: 'Onigiri set', price: 610)], currency: 'JPY'));
      expect(find.text('JPY 610'), findsOneWidget);
      expect(find.text('Items add up to JPY 610'), findsOneWidget);
      expect(find.textContaining('RM'), findsNothing);
    });
  });

  group('ReliefSummary', () {
    testWidgets('the tagged items in RM, the original in brackets', (t) async {
      await t.pumpWidget(_wrap(const ReliefSummary(
          items: [TxnItem(name: 'Book', price: 610, relief: 'Lifestyle'), TxnItem(name: 'Tea', price: 200)],
          reliefRemembered: false,
          currency: 'JPY',
          fxRate: _rate)));
      expect(find.text('Tax relief items: RM 15.74 (JPY 610)'), findsOneWidget);
    });

    testWidgets('an RM receipt as before', (t) async {
      await t.pumpWidget(_wrap(const ReliefSummary(
          items: [TxnItem(name: 'Book', price: 30, relief: 'Lifestyle')], reliefRemembered: false)));
      expect(find.text('Tax relief items: RM 30.00'), findsOneWidget);
    });
  });

  group('item sheet', () {
    test('the hint gives the typed original in RM', () {
      expect(aboutRm('610', 'JPY', _rate), 'about RM 15.74');
      expect(aboutRm('', 'JPY', _rate), isNull);
      expect(aboutRm('610', 'JPY', null), isNull);
      expect(aboutRm('5', kHomeCurrency, null), isNull);
    });

    testWidgets('a JPY item is typed in JPY with the RM below, updating as it is typed', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => showItemDialog(c, const TxnItem(name: 'Onigiri set', price: 610),
                currency: 'JPY', rate: _rate),
            child: const Text('open'),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Price (JPY)'), findsOneWidget);
      expect(find.text('about RM 15.74'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Price (JPY)'), '1000');
      await t.pump();
      expect(find.text('about RM 25.81'), findsOneWidget);
    });
  });

  group('validateReceipt in another currency', () {
    test('items equal to the original total: no warning', () {
      const p = ParsedReceipt(total: 610, items: [TxnItem(name: 'Onigiri set', price: 610)]);
      expect(validateReceipt(p, currency: 'JPY'), isEmpty);
    });

    test('a mismatch names the currency, not RM', () {
      const p = ParsedReceipt(total: 650, items: [TxnItem(name: 'Onigiri set', price: 610)]);
      final w = validateReceipt(p, currency: 'JPY');
      expect(w.single.kind, WarningKind.sumVsTotal);
      expect(w.single.message, 'Items add up to JPY 610 but the total is JPY 650.');
      expect(w.single.message, isNot(contains('RM')));
    });

    test('an RM receipt keeps its RM messages', () {
      const p = ParsedReceipt(total: 6.5, items: [TxnItem(name: 'Milo', price: 6.1)]);
      expect(validateReceipt(p).single.message, 'Items add up to RM 6.10 but the total is RM 6.50.');
    });
  });
}
