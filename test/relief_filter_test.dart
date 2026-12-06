// Tests for the transactions list's tax relief filter and the relief chips on each row (at most two, then "+n").
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/txn_filters.dart';

Txn _t(String store, List<String> reliefs, {double amount = 10}) => Txn(
      store: store,
      amount: amount,
      date: DateTime(2026, 12, 6),
      category: 'Shopping',
      items: [for (final r in reliefs) TxnItem(name: 'item', price: 5, relief: r)],
    );

/// Records holding lists compare by identity, so check each field.
void _expectChips(({List<String> shown, int more}) chips, List<String> shown, int more) {
  expect(chips.shown, shown);
  expect(chips.more, more);
}

void main() {
  group('tax relief filter', () {
    test('keeps only transactions with at least one relief item', () {
      final list = [_t('A', ['Lifestyle']), _t('B', ['']), _t('C', []), _t('D', ['', 'Sports'])];
      expect(withRelief(list).map((t) => t.store), ['A', 'D']);
      expect(hasRelief(list[1]), isFalse);
    });

    test('totals over the filtered list only count the shown transactions', () {
      final list = withRelief([_t('A', ['Lifestyle'], amount: 30), _t('B', [], amount: 99), _t('C', ['Sports'])]);
      expect(list.fold<double>(0, (a, t) => a + t.amount), 40);
      expect(list.fold<double>(0, (a, t) => a + t.reliefTotal), 10);
    });

    test('an empty list gives nothing', () => expect(withRelief(const []), isEmpty));
  });

  group('relief chips on a row', () {
    test('one or two reliefs are all shown, no "+n"', () {
      _expectChips(reliefChips(_t('A', ['Lifestyle'])), ['Lifestyle'], 0);
      _expectChips(reliefChips(_t('A', ['Lifestyle', 'Sports'])), ['Lifestyle', 'Sports'], 0);
    });

    test('more than two: the first two and how many more', () {
      final chips = reliefChips(_t('A', ['Lifestyle', 'Sports', 'Medical', 'Education']));
      expect(chips.shown, ['Lifestyle', 'Sports']);
      expect(chips.more, 2);
    });

    test('the same relief on several items is shown once', () {
      _expectChips(reliefChips(_t('A', ['Sports', 'Sports', 'Lifestyle', 'Sports'])), ['Sports', 'Lifestyle'], 0);
    });

    test('no relief items: no chips', () => _expectChips(reliefChips(_t('A', ['', ''])), [], 0));

    test('the limit can be changed', () => expect(reliefChips(_t('A', ['Sports', 'Lifestyle']), max: 1).more, 1));
  });
}
