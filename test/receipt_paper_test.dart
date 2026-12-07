// Receipt-paper detail: builds with 1 and 20 items, very long store names, another currency and a warranty, in light and dark and at the largest text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/receipt_paper.dart';

Widget _app(Widget child, {Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [child])),
      ),
    );

Txn _txn({int items = 1, String store = 'KEDAI RUNCIT AMAN', bool foreign = false, DateTime? warranty}) => Txn(
      id: 'abc123',
      store: store,
      amount: 45.9,
      date: DateTime(2026, 12, 8),
      category: 'Shopping',
      payment: 'Cash',
      serviceCharge: 2,
      discount: 1.5,
      items: [
        for (var i = 0; i < items; i++)
          TxnItem(name: 'Item number $i', qty: i.isEven ? 1 : 2, price: 2.5 + i, discount: i == 0 ? 0.5 : 0,
              relief: i == 0 ? 'Lifestyle' : ''),
      ],
      warrantyUntil: warranty,
      currency: foreign ? 'USD' : 'MYR',
      originalAmount: foreign ? 10 : null,
      fxRate: foreign ? 4.59 : null,
    );

void main() {
  for (final b in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('${b.name}, text x$scale: 1 item, 20 items and a very long store name', (t) async {
        for (final txn in [
          _txn(),
          _txn(items: 20),
          _txn(store: 'A VERY LONG MERCHANT NAME SDN BHD (123456-X) CAWANGAN KUALA LUMPUR SENTRAL STESEN 2'),
          _txn(items: 0, foreign: true, warranty: DateTime(2027, 12, 8)),
        ]) {
          await t.pumpWidget(_app(ReceiptPaper(txn), b: b, scale: scale));
          expect(t.takeException(), isNull);
          expect(find.text('TOTAL'), findsOneWidget);
        }
      });
    }
  }

  testWidgets('shows items, charges, relief, currency and warranty', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app(ReceiptPaper(_txn(items: 2, foreign: true, warranty: DateTime(2027, 1, 2)))));
    expect(find.text('Item number 0'), findsOneWidget);
    expect(find.text('2 × Item number 1'), findsOneWidget);
    expect(find.text('Tax relief: Lifestyle'), findsOneWidget);
    expect(find.text('Service charge'), findsOneWidget);
    expect(find.text('Paid USD 10.00 at 4.59'), findsOneWidget);
    expect(find.text('Warranty or return until 2 Jan 2027'), findsOneWidget);
    expect(find.bySemanticsLabel('Total RM 45.90'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a fetched rate shows its source and date', (t) async {
    final txn = Txn(
        store: 'Amazon',
        amount: 53.04,
        date: DateTime(2026, 12, 7),
        category: 'Shopping',
        currency: 'USD',
        originalAmount: 12,
        fxRate: 4.42,
        fxRateDate: DateTime(2026, 12, 7),
        fxRateSource: 'BNM');
    await t.pumpWidget(_app(ReceiptPaper(txn)));
    expect(find.text('Paid USD 12.00 at 4.42 (BNM, 7 Dec 2026)'), findsOneWidget);
  });

  test('the barcode is the same for the same id and differs for another', () {
    expect(Barcode.widths('abc123'), Barcode.widths('abc123'));
    expect(Barcode.widths('abc123'), isNot(Barcode.widths('xyz789')));
    expect(Barcode.widths('').every((w) => w >= 1 && w <= 3), isTrue);
  });

  test('the zigzag edge stays inside the box', () {
    final r = const ZigzagClipper().getClip(const Size(300, 200)).getBounds();
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(300.001));
    expect(r.top, 0);
    expect(r.bottom, 200);
  });
}
