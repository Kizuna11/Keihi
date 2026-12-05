// A saved transaction (one receipt) and its line items, as stored in Firestore.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'relief.dart';

double? _num(Object? v) => (v as num?)?.toDouble();

/// How an item's tax relief tag was decided (stored as TxnItem.reliefSource).
const kReliefSources = {'memory', 'rule', 'ai', 'manual'};

/// One line on the receipt. [price] is the line total, not the unit price.
/// [relief] is a [Relief.key], or '' if the item doesn't count towards tax relief.
/// [reliefSource] says who decided the tag: 'memory' (the user's past choice at this store), 'rule' (keyword
/// rules), 'ai' (Gemini) or 'manual' (the user on the review screen); '' when untagged or unknown (older data).
class TxnItem {
  final String name;
  final double qty;
  final double price;
  final String relief;
  final String reliefSource;
  const TxnItem({required this.name, this.qty = 1, required this.price, this.relief = '', this.reliefSource = ''});

  /// The same item with a different tag.
  TxnItem withRelief(String relief, String source) =>
      TxnItem(name: name, qty: qty, price: price, relief: relief, reliefSource: relief.isEmpty ? '' : source);

  /// 'reliefSource' is only written when known, so untagged items look as they did before.
  Map<String, dynamic> toMap() => {
        'name': name,
        'qty': qty,
        'price': price,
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
        relief: relief,
        reliefSource: relief.isNotEmpty && kReliefSources.contains(source) ? source : '');
  }
}

class Txn {
  final String? id;
  final String store;
  final double amount;
  final DateTime date;
  final String category;
  final String rawText;
  final String payment; // one of kPayments, or ''
  final String receiptNo;
  final double? serviceCharge;
  final double? discount;
  final List<TxnItem> items;

  const Txn({
    this.id,
    required this.store,
    required this.amount,
    required this.date,
    required this.category,
    required this.rawText,
    this.payment = '',
    this.receiptNo = '',
    this.serviceCharge,
    this.discount,
    this.items = const [],
  });

  /// Sum of the line items tagged with a tax relief.
  double get reliefTotal => items.where((i) => i.relief.isNotEmpty).fold(0, (a, i) => a + i.price);

  /// Fields saved to Firestore. `createdAt` is only added for new documents (see Repo.add).
  Map<String, dynamic> toMap() => {
        'store': store,
        'amount': amount,
        'date': Timestamp.fromDate(date),
        'category': category,
        'rawText': rawText,
        'payment': payment,
        'receiptNo': receiptNo,
        'serviceCharge': serviceCharge,
        'discount': discount,
        'items': [for (final i in items) i.toMap()],
      };

  factory Txn.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Txn(
      id: d.id,
      store: (m['store'] ?? '') as String,
      amount: (m['amount'] as num).toDouble(),
      date: (m['date'] as Timestamp).toDate(),
      category: (m['category'] ?? 'Others') as String,
      rawText: (m['rawText'] ?? '') as String,
      payment: (m['payment'] ?? '') as String,
      receiptNo: (m['receiptNo'] ?? '') as String,
      serviceCharge: _num(m['serviceCharge']),
      discount: _num(m['discount']),
      items: [
        for (final i in (m['items'] as List?) ?? const []) TxnItem.fromMap(Map<String, dynamic>.from(i as Map))
      ],
    );
  }
}
