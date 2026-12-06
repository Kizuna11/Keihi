import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/receipt_fallback.dart';

void main() {
  test('amountsIn reads two-decimal amounts and thousand separators', () {
    expect(amountsIn('TOTAL RM 23.40'), [23.40]);
    expect(amountsIn('GRAND TOTAL 1,234.50'), [1234.50]);
    expect(amountsIn('JUMLAH 18,90'), [18.90]);
    expect(amountsIn('QTY 3   ITEMS 12'), isEmpty);
  });

  test('fallback skips subtotal, cash and change rows', () {
    const ocr = '99 SPEED MART\n'
        'SUB TOTAL   22.50\n'
        'SST 6%   1.35\n'
        'ROUNDING   -0.05\n'
        'TOTAL   RM 23.80\n'
        'CASH   50.00\n'
        'CHANGE   26.20';
    final p = fallbackParse(ocr);
    expect(p.store, '99 SPEED MART');
    expect(p.total, 23.80);
    expect(p.totalLabel, 'TOTAL   RM 23.80');
  });

  test('fallback prefers GRAND TOTAL over a plain TOTAL row', () {
    const ocr = 'CAFE\nTOTAL QTY 3\nTOTAL   40.00\nSERVICE CHARGE 10%   4.00\nGRAND TOTAL   44.00';
    expect(fallbackParse(ocr).total, 44.00);
  });

  test('offline check rejects text that is not a receipt', () {
    expect(looksLikeReceipt('HAPPY BIRTHDAY\nLove you mum'), isFalse);
    expect(looksLikeReceipt('Meeting at 10.30 tomorrow'), isFalse);
    expect(fallbackParse('Welcome to Langkawi').isReceipt, isFalse);
    expect(looksLikeReceipt('KEDAI RUNCIT\nMILO 1KG 25.90\nTOTAL 25.90\nCASH 30.00'), isTrue);
  });

  test('items keep their tax relief; unknown relief keys are dropped', () {
    expect(TxnItem.fromMap({'name': 'Book', 'price': 59.9, 'relief': 'Lifestyle'}).relief, 'Lifestyle');
    expect(TxnItem.fromMap({'name': 'Milk', 'price': 7.5, 'relief': 'None'}).relief, '');
    expect(TxnItem.fromMap({'name': 'Old item', 'price': 1}).relief, '');
  });

  test('fallback reads the payment method from payment words', () {
    expect(paymentIn('TOTAL 23.80\nCASH 50.00\nCHANGE 26.20'), 'Cash');
    expect(paymentIn('TOTAL 18.90\nTNG EWALLET 18.90'), "Touch 'n Go eWallet");
    expect(paymentIn('VISA XXXX4321 120.00'), 'Debit/Credit card');
    expect(paymentIn('DuitNow QR 12.00'), 'DuitNow QR');
    expect(paymentIn('PAID BY FPX 45.00'), 'Online banking');
    expect(paymentIn('MEMBER CARD 1234\nCASH 20.00'), 'Cash'); // a loyalty card is not a card payment
    expect(paymentIn('CASHIER: ALI\nTOTAL 14.00'), ''); // CASHIER is not CASH
    expect(fallbackParse('KEDAI\nTOTAL 25.90\nTUNAI 30.00').payment, 'Cash');
  });

  test('an e-wallet beats a CASH row printed on the same receipt', () {
    expect(paymentIn('TOTAL 18.90\nGRABPAY 18.90\nCASH 0.00'), 'GrabPay');
  });

  test('an item discount is kept, stored only when set, and never negative', () {
    final i = TxnItem.fromMap({'name': 'Burger', 'price': 4.95, 'discount': -4.95});
    expect(i.discount, 4.95);
    expect(i.fullPrice, 9.90);
    expect(i.toMap()['discount'], 4.95);
    expect(const TxnItem(name: 'Milo', price: 5).toMap().containsKey('discount'), isFalse);
    expect(i.withRelief('Lifestyle', 'manual').discount, 4.95);
  });

  test('the receipt text is never written to Firestore', () {
    final t = Txn(store: 'FamilyMart', amount: 4.95, date: DateTime(2026, 12, 2), category: 'Food',
        rawText: 'Staff: SITI\nMember Account 210458360');
    expect(t.toMap().containsKey('rawText'), isFalse);
  });
}
