// A saved transaction (one receipt) and its line items, as stored in Firestore.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'currency.dart';
import 'relief.dart';

double? _num(Object? v) => (v as num?)?.toDouble();

/// How an item's tax relief tag was decided (stored as TxnItem.reliefSource).
const kReliefSources = {'memory', 'rule', 'ai', 'manual'};

/// One line on the receipt. [price] is the line total actually paid (after any discount on it), not the unit price.
/// [discount] is the amount taken off this line (a positive number, 0 if none), so [price] + [discount] is the
/// price before the discount.
/// [relief] is a [Relief.key], or '' if the item doesn't count towards tax relief.
/// [reliefSource] says who decided the tag: 'memory' (the user's past choice at this store), 'rule' (keyword
/// rules), 'ai' (Gemini) or 'manual' (the user on the review screen); '' when untagged or unknown (older data).
class TxnItem {
  final String name;
  final double qty;
  final double price;
  final double discount;
  final String relief;
  final String reliefSource;
  const TxnItem(
      {required this.name,
      this.qty = 1,
      required this.price,
      this.discount = 0,
      this.relief = '',
      this.reliefSource = ''});

  /// The line total before its discount.
  double get fullPrice => price + discount;

  /// The same item with a different tag.
  TxnItem withRelief(String relief, String source) =>
      TxnItem(
          name: name,
          qty: qty,
          price: price,
          discount: discount,
          relief: relief,
          reliefSource: relief.isEmpty ? '' : source);

  /// 'discount' and 'reliefSource' are only written when set, so other items look as they did before.
  Map<String, dynamic> toMap() => {
        'name': name,
        'qty': qty,
        'price': price,
        if (discount > 0) 'discount': discount,
        'relief': relief,
        if (reliefSource.isNotEmpty) 'reliefSource': reliefSource,
      };

  factory TxnItem.fromMap(Map<String, dynamic> m) {
    final r = (m['relief'] ?? '').toString();
    final relief = reliefOf(r) == null ? '' : r;
    final source = (m['reliefSource'] ?? '').toString();
    return TxnItem(
        name: (m['name'] ?? '').toString(),
        qty: _num(m['qty']) ?? 1,
        price: _num(m['price']) ?? 0,
        discount: (_num(m['discount']) ?? 0).abs(), // the AI sometimes writes a discount as a negative number
        relief: relief,
        reliefSource: relief.isNotEmpty && kReliefSources.contains(source) ? source : '');
  }
}

/// The stored values of Txn.source; anything else (or none) reads as 'scan', as before.
const kTxnSources = {'scan', 'manual', 'shared', 'recurring'};

class Txn {
  final String? id;
  final String store;
  final double amount;
  final DateTime date;
  final String category;
  /// The OCR text of the receipt. Kept only while the receipt is being reviewed and saved (to check the
  /// numbers and learn the total row), never written to Firestore: it can hold names, member and card numbers.
  final String rawText;
  final String payment; // one of kPayments, or ''
  final String receiptNo;
  final double? serviceCharge;
  final double? discount;
  final List<TxnItem> items;
  /// How it was added: 'scan' (a receipt photo), 'manual' (Add expense), 'shared' (a photo shared to Keihi
  /// from another app, read like a scan) or 'recurring' (Add expense started from a monthly bill suggestion).
  /// Older documents have no source and count as 'scan'.
  final String source;
  final String note; // optional, typed by the user; '' if none
  /// The user saved it with "Save and check later" and hasn't marked it as checked yet. Missing = false.
  final bool needsReview;
  /// UC06 (AI feedback): the user's answer to "Is this result correct?" ('good' or 'bad', '' if not given),
  /// and the AI source that read the receipt (the model name or 'fallback', '' for manual and older entries).
  final String aiFeedback, aiSource;
  /// Optional: the warranty or return period ends on this day. Missing = none.
  final DateTime? warrantyUntil;
  /// Paid in another currency: its ISO code, the amount in it and the rate used ([amount] is always the RM
  /// figure, so totals never change). Missing = 'MYR' with no original amount.
  final String currency;
  final double? originalAmount, fxRate;
  /// Optional, another currency only: the day the rate applies to (the nearest earlier published rate for the
  /// receipt date) and where it came from ('BNM', 'Blended' from the public rate service, or 'Typed' by the user).
  /// Missing = not known (receipts saved before rates were fetched, or a typed rate).
  final DateTime? fxRateDate;
  final String fxRateSource;

  const Txn({
    this.id,
    required this.store,
    required this.amount,
    required this.date,
    required this.category,
    this.rawText = '',
    this.payment = '',
    this.receiptNo = '',
    this.serviceCharge,
    this.discount,
    this.items = const [],
    this.source = 'scan',
    this.note = '',
    this.needsReview = false,
    this.aiFeedback = '',
    this.aiSource = '',
    this.warrantyUntil,
    this.currency = kHomeCurrency,
    this.originalAmount,
    this.fxRate,
    this.fxRateDate,
    this.fxRateSource = '',
  });

  /// True when it was paid in another currency and the original amount is known.
  bool get isForeign => currency != kHomeCurrency && originalAmount != null;

  /// Typed in, not read from a receipt: Add expense, also when started from a monthly bill suggestion.
  bool get isManual => source == 'manual' || source == 'recurring';

  /// The same transaction under [newId] (after Repo.add gave it one).
  Txn withId(String newId) => Txn(
        id: newId,
        store: store,
        amount: amount,
        date: date,
        category: category,
        rawText: rawText,
        payment: payment,
        receiptNo: receiptNo,
        serviceCharge: serviceCharge,
        discount: discount,
        items: items,
        source: source,
        note: note,
        needsReview: needsReview,
        aiFeedback: aiFeedback,
        aiSource: aiSource,
        warrantyUntil: warrantyUntil,
        currency: currency,
        originalAmount: originalAmount,
        fxRate: fxRate,
        fxRateDate: fxRateDate,
        fxRateSource: fxRateSource,
      );

  /// An item's price in RM: item prices are in the receipt's currency, so another currency is converted at [fxRate].
  double rmOf(TxnItem i) => isForeign && fxRate != null ? toRinggit(i.price, fxRate!) : i.price;

  /// Sum of the line items tagged with a tax relief, in RM.
  double get reliefTotal => items.where((i) => i.relief.isNotEmpty).fold(0, (a, i) => a + rmOf(i));

  /// Fields saved to Firestore. `createdAt` is only added for new documents (see Repo.add).
  /// [rawText] is left out on purpose (privacy).
  Map<String, dynamic> toMap() => {
        'store': store,
        'amount': amount,
        'date': Timestamp.fromDate(date),
        'category': category,
        'payment': payment,
        'receiptNo': receiptNo,
        'serviceCharge': serviceCharge,
        'discount': discount,
        'items': [for (final i in items) i.toMap()],
        'source': source,
        'note': note,
        'needsReview': needsReview,
        if (aiFeedback.isNotEmpty) 'aiFeedback': aiFeedback,
        if (aiSource.isNotEmpty) 'aiSource': aiSource,
        // Only written when set, so a receipt without one looks exactly as before (Repo.update removes it when cleared).
        if (warrantyUntil != null) 'warrantyUntil': Timestamp.fromDate(warrantyUntil!),
        // Only for another currency, so an RM receipt looks exactly as before (Repo.update removes them).
        if (isForeign) ...{
          'currency': currency,
          'originalAmount': originalAmount,
          'fxRate': ?fxRate,
          if (fxRateDate != null) 'fxRateDate': isoDay(fxRateDate!),
          if (fxRateSource.isNotEmpty) 'fxRateSource': fxRateSource,
        },
      };

  /// True while the warranty or return period has not ended (it ends at the end of that day).
  bool warrantyActive(DateTime now) =>
      warrantyUntil != null && !DateTime(warrantyUntil!.year, warrantyUntil!.month, warrantyUntil!.day + 1).isBefore(now);

  /// Days left until the warranty ends (0 on the last day), or null without an active one.
  int? warrantyDaysLeft(DateTime now) {
    if (!warrantyActive(now)) return null;
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(warrantyUntil!.year, warrantyUntil!.month, warrantyUntil!.day);
    return end.difference(today).inDays;
  }

  factory Txn.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) => Txn.fromMap(d.id, d.data()!);

  /// Reads a stored transaction. Fields added later (source, note...) are optional: a missing one gives the
  /// old behaviour.
  factory Txn.fromMap(String? id, Map<String, dynamic> m) {
    return Txn(
      id: id,
      store: (m['store'] ?? '') as String,
      amount: (m['amount'] as num).toDouble(),
      date: (m['date'] as Timestamp).toDate(),
      category: (m['category'] ?? 'Others') as String,
      payment: (m['payment'] ?? '') as String,
      receiptNo: (m['receiptNo'] ?? '') as String,
      serviceCharge: _num(m['serviceCharge']),
      discount: _num(m['discount']),
      items: [
        for (final i in (m['items'] as List?) ?? const []) TxnItem.fromMap(Map<String, dynamic>.from(i as Map))
      ],
      source: kTxnSources.contains(m['source']) ? m['source'] as String : 'scan',
      note: (m['note'] ?? '').toString(),
      needsReview: m['needsReview'] == true,
      aiFeedback: switch (m['aiFeedback']) { 'good' => 'good', 'bad' => 'bad', _ => '' },
      aiSource: (m['aiSource'] ?? '').toString(),
      warrantyUntil: m['warrantyUntil'] is Timestamp ? (m['warrantyUntil'] as Timestamp).toDate() : null,
      currency: currencyOf(m['currency']),
      originalAmount: _num(m['originalAmount']),
      fxRate: _num(m['fxRate']),
      fxRateDate: parseIsoDay(m['fxRateDate']),
      fxRateSource: (m['fxRateSource'] ?? '').toString(),
    );
  }
}
