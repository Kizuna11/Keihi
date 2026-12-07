// Tests for Teach Keihi: the store key normaliser, grouping duplicates, matching by alias, likely duplicates, merge and rename writes, category changes with and without past receipts, and old entries without the new fields.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/memory/store_groups.dart';
import 'package:keihi/memory/store_memory.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/repo.dart';

StoreMemory _m(String key, String from, {String to = '', String category = '', int scans = 0, List<String> aliases = const [], List<String> notSame = const []}) =>
    StoreMemory(key: key, from: from, to: to, category: category, scans: scans, aliases: aliases, notSame: notSame);

Txn _t(String id, String store, String category, DateTime date) =>
    Txn(id: id, store: store, amount: 10, date: date, category: category);

void main() {
  group('normStoreKey', () {
    test('case, punctuation, spaces and company words', () {
      expect(normStoreKey('MR. D.I.Y,(H) SDN. BHD,'), 'mr diy');
      expect(normStoreKey('Mr DIY'), 'mr diy');
      expect(normStoreKey('FamilyMart Sdn Bhd'), 'familymart');
      expect(normStoreKey('  FAMILYMART   '), 'familymart');
      expect(normStoreKey('Tesco Stores (M) Sdn. Bhd. (123456-X)'), 'tesco stores');
      expect(normStoreKey('AEON BIG (M) BERHAD'), 'aeon big');
      expect(normStoreKey("McDonald's"), 'mcdonalds');
      expect(normStoreKey('Fresh Choice,'), 'fresh choice');
    });

    test('accents', () {
      expect(normStoreKey('Café Bonjour'), 'cafe bonjour');
      expect(normStoreKey('CAFÉ BONJOUR'), normStoreKey('Cafe Bonjour'));
    });

    test('nothing left is empty', () {
      expect(normStoreKey('SDN BHD'), '');
      expect(normStoreKey(''), '');
    });
  });

  group('grouping', () {
    test('the same store written differently is one group, with the entry that has a category first', () {
      final groups = groupStores([
        _m('mrdiyhsdnbhd', 'MR. D.I.Y,(H) SDN. BHD,', scans: 4),
        _m('mrdiy', 'Mr DIY', category: 'Shopping', scans: 1),
        _m('familymart', 'FamilyMart', category: 'Food', scans: 3),
        _m('familymartsdnbhd', 'FAMILYMART SDN BHD', category: 'Food', scans: 2),
        _m('kfc', 'KFC'), // an old entry with only a name, no category
      ]);
      expect(groups, hasLength(3));
      final diy = groups.firstWhere((g) => g.key == 'mr diy');
      expect(diy.isDuplicate, isTrue);
      expect(diy.primary.key, 'mrdiy', reason: 'the one with a category');
      expect(diy.category, 'Shopping');
      expect(diy.scans, 5);
      expect(diy.label, 'Mr DIY');
      final fm = groups.firstWhere((g) => g.key == 'familymart');
      expect(fm.keys, ['familymart', 'familymartsdnbhd']);
      expect(groups.firstWhere((g) => g.key == 'kfc').category, '');
    });

    test('an alias joins a group', () {
      final groups = groupStores([
        _m('freshchoice', 'Fresh Choice', category: 'Groceries'),
        _m('freshcoice', 'Fresh coicE', to: 'Fresh Choice'),
      ]);
      expect(groups.single.entries, hasLength(2));
    });

    test('old entries without aliases, notSame or updatedAt read as before', () {
      final m = StoreMemory.fromMap('kfc', {'from': 'KFC', 'to': '', 'category': 'Food', 'scans': 2});
      expect(m.aliases, isEmpty);
      expect(m.notSame, isEmpty);
      expect(m.updatedAt, isNull);
      expect(m.name, 'KFC');
      final n = StoreMemory.fromMap('k', {
        'from': 'X',
        'aliases': ['Y', 3, ''],
        'notSame': ['z'],
        'updatedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
      });
      expect(n.aliases, ['Y']);
      expect(n.notSame, ['z']);
      expect(n.updatedAt, DateTime(2026, 12, 1));
    });
  });

  group('matching (scan and save)', () {
    final memories = {
      'freshchoice': _m('freshchoice', 'Fresh Choice', category: 'Groceries', aliases: ['Fresh coicE']),
      'mrdiy': _m('mrdiy', 'MR DIY', to: 'Mr DIY', category: 'Shopping'),
      'tesco': _m('tesco', 'TESCO', category: 'Groceries'),
    };
    StoreMemory? find(String s) => findMemory(memories, s, Repo.storeKey);

    test('exact key first, then the corrected name', () {
      expect(find('TESCO')?.key, 'tesco');
      expect(find('Mr DIY')?.key, 'mrdiy');
    });

    test('a renamed garbled spelling still matches through its alias', () {
      expect(find('FRESH COICE')?.key, 'freshchoice');
    });

    test('the same store with company words matches by its normalised name', () {
      expect(find('MR. D.I.Y,(H) SDN. BHD,')?.key, 'mrdiy');
      expect(find('Tesco Sdn Bhd')?.key, 'tesco');
    });

    test('another store does not match', () {
      expect(find('Giant'), isNull);
      expect(find(''), isNull);
    });
  });

  group('duplicates', () {
    test('very similar names are suggested; "Not the same" hides the pair', () {
      final groups = groupStores([
        _m('freshchoice', 'Fresh Choice', category: 'Groceries', scans: 3),
        _m('freshcoice', 'Fresh coicE', scans: 1),
        _m('kfc', 'KFC'),
        _m('kfd', 'KFD'), // short names are never guessed
      ]);
      final s = duplicateSuggestions(groups);
      expect(s, hasLength(1));
      expect({s.single.group.name, s.single.other!.name}, {'Fresh Choice', 'Fresh coicE'});
      final dismissed = groupStores([
        _m('freshchoice', 'Fresh Choice', notSame: ['freshcoice']),
        _m('freshcoice', 'Fresh coicE'),
      ]);
      expect(duplicateSuggestions(dismissed), isEmpty);
    });

    test('a group of several entries is itself a suggestion; Needs attention', () {
      final groups = groupStores([
        _m('familymart', 'FamilyMart', category: 'Food'),
        _m('familymartsdnbhd', 'FAMILYMART SDN BHD', category: 'Food'),
        _m('kfc', 'KFC'),
        _m('shell', 'Shell', category: 'Others'),
        _m('tesco', 'Tesco', category: 'Groceries'),
      ]);
      final s = duplicateSuggestions(groups);
      expect(s.single.other, isNull);
      expect([for (final g in groups) if (needsAttention(g, s)) g.label]..sort(), ['FamilyMart', 'KFC', 'Shell']);
    });

    test('edit distance', () {
      expect(editDistance('fresh coice', 'fresh choice'), 1);
      expect(editDistance('kitten', 'sitting'), 3);
      expect(similarNames('watsons', 'watson'), isTrue);
      expect(similarNames('guardian', 'giant'), isFalse);
    });
  });

  group('writes', () {
    test('merge: one entry kept, the other names become aliases, items and scans added, nothing else deleted', () {
      final into = groupStores([
        StoreMemory(key: 'freshchoice', from: 'Fresh Choice', category: 'Groceries', scans: 3, items: const {
          'milk': (name: 'Milk', relief: ''),
        }),
      ]).single;
      final from = groupStores([
        StoreMemory(key: 'freshcoice', from: 'Fresh coicE', scans: 1, items: const {
          'milk': (name: 'MILK', relief: 'x'),
          'book': (name: 'Book', relief: 'Lifestyle'),
        }),
      ]).single;
      final w = mergeWrites(into, from);
      expect(w.key, 'freshchoice');
      expect(w.delete, ['freshcoice']);
      expect(w.update['aliases'], ['Fresh coicE']);
      expect(w.update['scans'], 4);
      expect(w.update.containsKey('category'), isFalse, reason: "the kept entry's category stays");
      final items = w.update['items'] as Map;
      expect(items.keys, containsAll(['milk', 'book']));
      expect((items['milk'] as Map)['n'], 'Milk', reason: "the kept entry's own choice wins");
      // After the merge, the garbled spelling still finds the kept entry.
      final after = {'freshchoice': StoreMemory(key: 'freshchoice', from: 'Fresh Choice', aliases: List<String>.from(w.update['aliases'] as List))};
      expect(findMemory(after, 'Fresh coicE', Repo.storeKey)?.key, 'freshchoice');
    });

    test('rename: the new name shows, the old spelling stays as an alias', () {
      final g = groupStores([_m('freshcoice', 'Fresh coicE', category: 'Groceries')]).single;
      final w = renameWrites(g, 'Fresh Choice');
      expect(w['freshcoice']!['to'], 'Fresh Choice');
      expect(w['freshcoice']!['aliases'], ['Fresh coicE']);
    });

    test('category change: without "update past receipts" no receipt changes; with it, only that store\'s', () {
      final g = groupStores([
        _m('mrdiy', 'Mr DIY', category: 'Others'),
        _m('mrdiyhsdnbhd', 'MR. D.I.Y,(H) SDN. BHD,'),
      ]).single;
      final txns = [
        _t('1', 'MR. D.I.Y,(H) SDN. BHD,', 'Others', DateTime(2026, 11, 2)),
        _t('2', 'Mr DIY', 'Others', DateTime(2026, 12, 3)),
        _t('3', 'Mr DIY', 'Shopping', DateTime(2026, 10, 1)), // already right
        _t('4', 'Tesco', 'Others', DateTime(2026, 12, 4)), // another store
      ];
      expect(usageOf(g, txns).count, 3);
      expect(usageOf(g, txns).last, DateTime(2026, 12, 3));
      expect([for (final t in receiptsToRecategorize(g, txns, 'Shopping')) t.id], ['1', '2']);
      expect(receiptsToRecategorize(g, txns, 'Others').map((t) => t.id), ['3']);
    });
  });
}
