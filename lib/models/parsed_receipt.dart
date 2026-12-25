// What a scan produced (from Gemini or the offline fallback), before the user reviews and saves it.
import 'currency.dart';
import 'txn.dart';

class ParsedReceipt {
  final String store;
  final double? total;
  final String totalLabel; // the printed row the total was read from
  final bool totalInText; // false when the total isn't anywhere in the OCR text, so it needs checking
  final DateTime? date;
  final String category;
  final String payment; // one of kPayments, or ''
  final String receiptNo;
  /// The warranty or return period end printed on the receipt, if any (the AI's answer, checked by the app).
  final DateTime? warrantyUntil;
  final double? serviceCharge, discount;
  final List<TxnItem> items;
  final bool fromAi; // false when Gemini failed and the regex fallback was used
  final String source; // the AI model that produced this result, or 'fallback' for the regex fallback
  final bool aiBusy; // true when every AI model failed (quota, overload, timeout, bad reply)
  final String aiError; // short reason the last AI call failed, shown on the review screen; '' if none
  final bool isReceipt; // false for photos that aren't a receipt (a selfie, a screenshot of a chat, a menu...)
  final String notReceiptReason; // short explanation shown to the user when isReceipt is false
  /// Fields filled from the user's past receipts at this store (see applyMemory): 'category', 'payment',
  /// 'total', 'relief'.
  final Set<String> remembered;
  /// The currency printed on the receipt (the AI's optional ISO code); 'MYR' when none. In another currency,
  /// [total] and the item prices are in that currency.
  final String currency;
  const ParsedReceipt({
    this.isReceipt = true,
    this.notReceiptReason = '',
    this.store = '',
    this.total,
    this.totalLabel = '',
    this.totalInText = true,
    this.date,
    this.category = 'Others',
    this.payment = '',
    this.receiptNo = '',
    this.warrantyUntil,
    this.serviceCharge,
    this.discount,
    this.items = const [],
    this.fromAi = false,
    this.source = 'fallback',
    this.aiBusy = false,
    this.aiError = '',
    this.remembered = const {},
    this.currency = kHomeCurrency,
  });

  ParsedReceipt copyWith({
    String? category,
    String? payment,
    double? total,
    String? totalLabel,
    bool? totalInText,
    List<TxnItem>? items,
    Set<String>? remembered,
  }) =>
      ParsedReceipt(
        isReceipt: isReceipt,
        notReceiptReason: notReceiptReason,
        store: store,
        total: total ?? this.total,
        totalLabel: totalLabel ?? this.totalLabel,
        totalInText: totalInText ?? this.totalInText,
        date: date,
        category: category ?? this.category,
        payment: payment ?? this.payment,
        receiptNo: receiptNo,
        warrantyUntil: warrantyUntil,
        serviceCharge: serviceCharge,
        discount: discount,
        items: items ?? this.items,
        fromAi: fromAi,
        source: source,
        aiBusy: aiBusy,
        aiError: aiError,
        remembered: remembered ?? this.remembered,
        currency: currency,
      );
}
