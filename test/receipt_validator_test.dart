// Tests for validateReceipt (UC07): items, subtotal, charges, tax, discount, rounding and the total.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/parsed_receipt.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/receipt_validator.dart';

List<WarningKind> _kinds(List<ReceiptWarning> w) => [for (final x in w) x.kind];

TxnItem _item(String name, double price) => TxnItem(name: name, price: price);

/// A typical receipt: subtotal 22.50 + SST 1.35 = 23.85.
const _ocr = 'KEDAI AH SENG\n'
    'MILO 1KG   18.00\n'
    'ROTI   4.50\n'
    'SUBTOTAL   22.50\n'
    'SST 6%   1.35\n'
    'TOTAL   RM 23.85\n'
    'CASH   50.00\n'
    'CHANGE   26.15';

const _items = [TxnItem(name: 'Milo 1kg', price: 18.00), TxnItem(name: 'Roti', price: 4.50)];

void main() {
  group('OCR row readers', () {
    test('subtotal, tax and service charge rows are read', () {
      expect(ocrSubtotal(_ocr), 22.50);
      expect(ocrTax(_ocr), 1.35);
      expect(ocrServiceCharge('SERVICE CHARGE 10%   4.00'), 4.00);
    });

    test('"TOTAL INCL. SST" and "TAX INVOICE" are not tax rows', () {
      expect(ocrTax('TAX INVOICE 0001.00\nTOTAL INCL. SST   23.85'), isNull);
    });

    test('a service charge row is not read as tax', () {
      expect(ocrTax('SERVICE CHARGE 10%   4.00'), isNull);
    });
  });

  group('validateReceipt', () {
    test('a consistent receipt has no warnings', () {
      const p = ParsedReceipt(total: 23.85, items: _items, fromAi: true);
      expect(validateReceipt(p, ocrText: _ocr), isEmpty);
    });

    test('a 2-sen rounding difference is allowed', () {
      const ocr = 'KFC\nSUBTOTAL 17.85\nSST 6% 1.07\nROUNDING ADJ -0.02\nTOTAL 18.90';
      expect(validateReceipt(const ParsedReceipt(total: 18.90), ocrText: ocr), isEmpty);
    });

    test('a 5-sen rounding difference is allowed', () {
      const ocr = 'CAFE\nSUBTOTAL 18.95\nTOTAL 18.90';
      expect(validateReceipt(const ParsedReceipt(total: 18.90), ocrText: ocr), isEmpty);
    });

    test('a 6-sen difference is a mismatch', () {
      const ocr = 'CAFE\nSUBTOTAL 18.96\nTOTAL 18.90';
      expect(_kinds(validateReceipt(const ParsedReceipt(total: 18.90), ocrText: ocr)), [WarningKind.sumVsTotal]);
    });

    test('a clear mismatch shows the numbers', () {
      const ocr = 'CAFE\nSUBTOTAL 40.00\nSST 6% 2.40\nTOTAL 52.40';
      final w = validateReceipt(const ParsedReceipt(total: 52.40), ocrText: ocr);
      expect(_kinds(w), [WarningKind.sumVsTotal]);
      expect(w.single.message, 'Subtotal RM 40.00 + tax RM 2.40 = RM 42.40, but the total is RM 52.40.');
      expect(w.single.severity, WarningSeverity.warning);
    });

    test('a missing total is an error', () {
      final w = validateReceipt(const ParsedReceipt(items: _items), ocrText: _ocr);
      expect(_kinds(w), [WarningKind.totalMissing]);
      expect(w.single.severity, WarningSeverity.error);
    });

    test('a zero total is an error', () {
      expect(_kinds(validateReceipt(const ParsedReceipt(total: 0))), [WarningKind.totalNotPositive]);
    });

    test('a negative total is an error', () {
      final w = validateReceipt(const ParsedReceipt(total: -5));
      expect(_kinds(w), [WarningKind.totalNotPositive]);
      expect(w.single.severity, WarningSeverity.error);
    });

    test('without a subtotal, items that add up to the total are fine', () {
      const p = ParsedReceipt(total: 22.50, items: _items);
      expect(validateReceipt(p, ocrText: 'KEDAI\nMILO 18.00\nROTI 4.50\nTOTAL 22.50'), isEmpty);
    });

    test('without a subtotal or items, only the total itself is checked', () {
      expect(validateReceipt(const ParsedReceipt(total: 10), ocrText: 'SHOP\nTOTAL 10.00'), isEmpty);
    });

    test('items that do not add up to the total (no subtotal)', () {
      final p = ParsedReceipt(total: 25.40, items: [_item('Nasi lemak', 12.00), _item('Teh tarik', 11.40)]);
      final w = validateReceipt(p);
      expect(_kinds(w), [WarningKind.sumVsTotal]);
      expect(w.single.message, 'Items add up to RM 23.40 but the total is RM 25.40.');
    });

    test('items that do not add up to the subtotal', () {
      final p = ParsedReceipt(total: 23.85, items: [_item('Milo 1kg', 18.00)]);
      final w = validateReceipt(p, ocrText: _ocr);
      expect(_kinds(w), [WarningKind.itemsVsSubtotal]);
      expect(w.single.message, 'Items add up to RM 18.00 but the subtotal is RM 22.50.');
    });

    test('a discount is subtracted', () {
      const ocr = 'SHOP\nSUBTOTAL 50.00\nVOUCHER 5.00\nTOTAL 45.00';
      expect(validateReceipt(const ParsedReceipt(total: 45, discount: 5), ocrText: ocr), isEmpty);
    });

    test('FamilyMart: one item with 50% off after the subtotal has no warnings', () {
      const ocr = 'FamilyMart\nSpicy Chiki Cheese Burger ea 9.90\nSUBTOTAL 9.90\nDGSF@50%OFF -4.95\n'
          'TOTAL 4.95\nDuitNow -4.95';
      const p = ParsedReceipt(
          total: 4.95,
          discount: 4.95,
          items: [TxnItem(name: 'Spicy Chiki Cheese Burger', price: 4.95, discount: 4.95)],
          fromAi: true);
      expect(validateReceipt(p, ocrText: ocr), isEmpty);
    });

    test('item discounts without a receipt discount still add up', () {
      const ocr = 'SHOP\nBOOK 30.00\nDISC -5.00\nPEN 5.00\nSUBTOTAL 35.00\nTOTAL 30.00';
      const p = ParsedReceipt(
          total: 30, items: [TxnItem(name: 'Book', price: 25, discount: 5), TxnItem(name: 'Pen', price: 5)]);
      expect(validateReceipt(p, ocrText: ocr), isEmpty);
    });

    test('a subtotal printed after item discounts is not reduced twice', () {
      const ocr = 'SHOP\nBOOK 30.00\nDISC -5.00\nPEN 5.00\nSUBTOTAL 30.00\nTOTAL 30.00';
      const p = ParsedReceipt(
          total: 30,
          discount: 5,
          items: [TxnItem(name: 'Book', price: 25, discount: 5), TxnItem(name: 'Pen', price: 5)]);
      expect(validateReceipt(p, ocrText: ocr), isEmpty);
    });

    test('without a subtotal, items before their discounts minus the discount make the total', () {
      const p = ParsedReceipt(total: 25, discount: 5, items: [TxnItem(name: 'Book', price: 25, discount: 5)]);
      expect(validateReceipt(p), isEmpty);
    });

    test('a discount missing from the sum causes a mismatch', () {
      const ocr = 'SHOP\nSUBTOTAL 50.00\nVOUCHER 5.00\nTOTAL 45.00';
      expect(_kinds(validateReceipt(const ParsedReceipt(total: 45), ocrText: ocr)), [WarningKind.sumVsTotal]);
    });

    test('the AI service charge is added', () {
      const ocr = 'RESTORAN\nSUBTOTAL 40.00\nSC 10% 4.00\nTOTAL 44.00';
      expect(validateReceipt(const ParsedReceipt(total: 44, serviceCharge: 4), ocrText: ocr), isEmpty);
    });

    test('a service charge printed on the receipt is used when the AI gave none', () {
      const ocr = 'RESTORAN\nSUBTOTAL 40.00\nSERVICE CHARGE 10% 4.00\nTOTAL 44.00';
      expect(validateReceipt(const ParsedReceipt(total: 44), ocrText: ocr), isEmpty);
    });

    test('subtotal, service charge, tax and discount together', () {
      const ocr = 'RESTORAN\nSUBTOTAL 100.00\nSERVICE CHARGE 10% 10.00\nSST 6% 6.60\nDISCOUNT 16.60\nTOTAL 100.00';
      expect(validateReceipt(const ParsedReceipt(total: 100, discount: 16.60), ocrText: ocr), isEmpty);
    });

    test('a total that is not printed on the receipt', () {
      final w = validateReceipt(const ParsedReceipt(total: 99.99), ocrText: 'SHOP\nMILO 10.00\nTOTAL 10.00');
      expect(_kinds(w), contains(WarningKind.totalNotInText));
    });

    test('AI and OCR disagree on the total: both values are offered', () {
      const ocr = 'SHOP\nMILO 18.00\nROTI 4.50\nSUBTOTAL 22.50\nTOTAL 22.50\nCASH 25.00';
      final w = validateReceipt(const ParsedReceipt(total: 25.00, fromAi: true), ocrText: ocr);
      final d = w.firstWhere((x) => x.kind == WarningKind.ocrDisagrees);
      expect(d.aiTotal, 25.00);
      expect(d.ocrTotal, 22.50);
      expect(_kinds(w), isNot(contains(WarningKind.totalNotInText)), reason: 'the pick card covers it');
    });

    test('the pick stays available after the user picks the OCR total', () {
      const ocr = 'SHOP\nSUBTOTAL 22.50\nTOTAL 22.50\nCASH 25.00';
      final w = validateReceipt(const ParsedReceipt(total: 22.50, fromAi: true), ocrText: ocr, aiTotal: 25.00);
      expect(_kinds(w), [WarningKind.ocrDisagrees]);
    });

    test('no AI/OCR comparison for a fallback result', () {
      const ocr = 'SHOP\nSUBTOTAL 22.50\nTOTAL 22.50';
      expect(validateReceipt(const ParsedReceipt(total: 22.50), ocrText: ocr), isEmpty);
    });
  });
}
