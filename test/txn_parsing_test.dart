// Tests for reading stored transactions (Txn.fromMap): old documents without the newer optional fields.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';

/// A transaction as older versions of the app saved it, without any of the newer fields.
Map<String, dynamic> _oldDoc() => {
      'store': 'KFC',
      'amount': 18.9,
      'date': Timestamp.fromDate(DateTime(2026, 11, 3)),
      'category': 'Food',
      'payment': 'Cash',
      'receiptNo': 'A123',
      'items': [
        {'name': 'Zinger', 'qty': 1, 'price': 18.9, 'relief': ''}
      ],
    };

void main() {
  test('an old document reads as a scanned receipt with no note', () {
    final t = Txn.fromMap('id1', _oldDoc());
    expect(t.id, 'id1');
    expect(t.store, 'KFC');
    expect(t.amount, 18.9);
    expect(t.items.single.name, 'Zinger');
    expect(t.source, 'scan');
    expect(t.isManual, isFalse);
    expect(t.note, '');
    expect(t.needsReview, isFalse);
    expect(t.aiFeedback, '');
    expect(t.aiSource, '');
  });

  test('AI feedback and source are read; an unknown feedback value is dropped', () {
    final t = Txn.fromMap('a', {..._oldDoc(), 'aiFeedback': 'good', 'aiSource': 'gemini-3.5-flash-lite'});
    expect(t.aiFeedback, 'good');
    expect(t.aiSource, 'gemini-3.5-flash-lite');
    expect(Txn.fromMap('b', {..._oldDoc(), 'aiFeedback': 'maybe'}).aiFeedback, '');
  });

  test('empty AI feedback and source are not written', () {
    final m = Txn(store: 'S', amount: 1, date: DateTime(2026, 12, 6), category: 'Food').toMap();
    expect(m.containsKey('aiFeedback'), isFalse);
    expect(m.containsKey('aiSource'), isFalse);
  });

  test('needsReview is read, and anything but true counts as false', () {
    expect(Txn.fromMap('a', {..._oldDoc(), 'needsReview': true}).needsReview, isTrue);
    expect(Txn.fromMap('b', {..._oldDoc(), 'needsReview': false}).needsReview, isFalse);
    expect(Txn.fromMap('c', {..._oldDoc(), 'needsReview': 'yes'}).needsReview, isFalse);
  });

  test('a manual expense keeps its source and note', () {
    final t = Txn.fromMap('id2', {..._oldDoc(), 'source': 'manual', 'note': 'team lunch'});
    expect(t.isManual, isTrue);
    expect(t.note, 'team lunch');
  });

  test('an unknown source counts as a scan', () {
    expect(Txn.fromMap('id3', {..._oldDoc(), 'source': 'something'}).source, 'scan');
  });

  test('source and note are written, and read back the same', () {
    final t = Txn(store: 'Parking', amount: 3, date: DateTime(2026, 12, 6), category: 'Transport',
        source: 'manual', note: 'KLCC');
    final back = Txn.fromMap('x', t.toMap());
    expect(back.source, 'manual');
    expect(back.note, 'KLCC');
  });
}
