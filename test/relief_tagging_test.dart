// Tests for how a tax relief tag is decided: memory beats rule beats Gemini, and the stored tag source.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/memory/store_memory.dart';
import 'package:keihi/models/parsed_receipt.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/review_sections.dart';
import 'package:keihi/services/relief_tagging.dart';

TxnItem _ai(String name, [String relief = '']) => TxnItem(name: name, price: 10, relief: relief);

void main() {
  group('rule beats Gemini', () {
    test('a rule match replaces a different AI suggestion', () {
      final t = tagItem(_ai('ASUS Laptop', 'Sports'), kReliefs);
      expect((t.relief, t.reliefSource), ('Lifestyle', 'rule'));
    });

    test('a rule match tags an item the AI left untagged', () {
      final t = tagItem(_ai('Gym membership'), kReliefs);
      expect((t.relief, t.reliefSource), ('Sports', 'rule'));
    });

    test('no rule: a valid AI suggestion is kept and marked ai', () {
      final t = tagItem(_ai('Atomic Habits', 'Lifestyle'), kReliefs);
      expect((t.relief, t.reliefSource), ('Lifestyle', 'ai'));
    });

    test("no rule: an AI suggestion that the relief's excludes reject is dropped", () {
      final t = tagItem(_ai('Adidas Ultraboost shoes', 'Sports'), kReliefs);
      expect((t.relief, t.reliefSource), ('', ''));
    });

    test('an unknown AI key is dropped', () {
      expect(tagItem(_ai('Something', 'None'), kReliefs).relief, '');
      expect(tagItem(_ai('Something', 'Made up'), kReliefs).relief, '');
    });

    test('the AI cannot tag a relief only the user may pick (ai == false)', () {
      expect(tagItem(_ai('Klinik bill for mum', 'Parents medical'), kReliefs).relief, '');
    });

    test('a jersey stays untagged even if the AI says Sports', () {
      expect(tagItem(_ai('Harimau Malaya jersey', 'Sports'), kReliefs).relief, '');
    });
  });

  group('memory beats rule beats Gemini', () {
    const parsed = ParsedReceipt(store: 'Harvey Norman', total: 30, items: [
      TxnItem(name: 'Dell laptop', price: 10, relief: 'Sports'), // rule says Lifestyle
      TxnItem(name: 'Gym membership', price: 10), // rule says Sports
      TxnItem(name: 'Atomic Habits', price: 10, relief: 'Lifestyle'), // no rule: AI kept
    ]);
    // Last time, the user untagged the laptop (bought for someone else) and tagged the gym fee as Medical.
    const memory = StoreMemory(key: 'harveynorman', from: 'Harvey Norman', items: {
      'delllaptop': (name: 'Dell laptop', relief: ''),
      'gymmembership': (name: 'Gym membership', relief: 'Medical'),
    });

    test('the full order', () {
      final ruled = parsed.copyWith(items: tagItems(parsed.items, kReliefs));
      expect([for (final i in ruled.items) (i.relief, i.reliefSource)],
          [('Lifestyle', 'rule'), ('Sports', 'rule'), ('Lifestyle', 'ai')]);

      final p = applyMemory(ruled, memory, 'HARVEY NORMAN\nTOTAL 30.00');
      expect([for (final i in p.items) (i.relief, i.reliefSource)],
          [('', ''), ('Medical', 'memory'), ('Lifestyle', 'ai')]);
      expect(p.remembered, contains('relief'));
    });

    test('memory that agrees with the rule is still marked memory, but nothing changed', () {
      const agree = StoreMemory(key: 'x', from: 'X', items: {'gymmembership': (name: 'Gym membership', relief: 'Sports')});
      final ruled = ParsedReceipt(store: 'X', items: tagItems(const [TxnItem(name: 'Gym membership', price: 10)], kReliefs));
      final p = applyMemory(ruled, agree, '');
      expect(p.items.single.reliefSource, 'memory');
      expect(p.remembered, isNot(contains('relief')));
    });
  });

  group('stored tag source', () {
    test('older items without reliefSource still load', () {
      final i = TxnItem.fromMap({'name': 'Book', 'price': 59.9, 'relief': 'Lifestyle'});
      expect((i.relief, i.reliefSource), ('Lifestyle', ''));
    });

    test('reliefSource is saved and loaded', () {
      const i = TxnItem(name: 'Laptop', price: 3000, relief: 'Lifestyle', reliefSource: 'rule');
      expect(i.toMap()['reliefSource'], 'rule');
      expect(TxnItem.fromMap(i.toMap()).reliefSource, 'rule');
    });

    test('untagged items do not write reliefSource; odd values are dropped', () {
      expect(const TxnItem(name: 'Milo', price: 5).toMap().containsKey('reliefSource'), isFalse);
      expect(TxnItem.fromMap({'name': 'x', 'price': 1, 'relief': 'Sports', 'reliefSource': 'hacker'}).reliefSource, '');
    });

    test('labels shown on the review screen', () {
      expect(reliefSourceLabel('rule'), 'Rule');
      expect(reliefSourceLabel('ai'), 'AI suggested');
      expect(reliefSourceLabel('memory'), 'From your past receipts');
      expect(reliefSourceLabel('manual'), isNull);
      expect(reliefSourceLabel(''), isNull);
    });
  });
}
