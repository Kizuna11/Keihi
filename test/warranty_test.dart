// Tests for warranty and return reminders: the optional field, quick chips, the badge and filter, and reminders
// (7 days before, cancelled when cleared or deleted, only the signed-in account's, budget alerts once).
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/budgets.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/review_sections.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/reminders.dart';
import 'package:keihi/services/txn_filters.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/transaction_tile.dart';

class _FakeBackend implements NotificationBackend {
  final scheduled = <int, DateTime>{};
  final shown = <int>[];
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> showNow(int id, String title, String body) async => shown.add(id);
  @override
  Future<void> scheduleAt(int id, DateTime when, String title, String body) async => scheduled[id] = when;
  @override
  Future<void> scheduleMonthly(int id, DateTime first, String title, String body) async => scheduled[id] = first;
  @override
  Future<void> cancel(int id) async => scheduled.remove(id);
  @override
  Future<List<int>> pendingIds() async => scheduled.keys.toList();
  @override
  Future<void> cancelAll() async => scheduled.clear();
}

final _now = DateTime(2026, 12, 7, 12);
Txn _t(String id, DateTime? until) =>
    Txn(id: id, store: 'Harvey Norman', amount: 999, date: DateTime(2026, 12, 1), category: 'Shopping', warrantyUntil: until);

void main() {
  group('field', () {
    test('missing means none, and it is not written when there is none', () {
      final old = Txn.fromMap('a', {'store': 'X', 'amount': 5, 'date': Timestamp.fromDate(_now), 'category': 'Food'});
      expect(old.warrantyUntil, isNull);
      expect(old.toMap().containsKey('warrantyUntil'), isFalse);
      final set = _t('b', DateTime(2027, 12, 1));
      expect((set.toMap()['warrantyUntil'] as Timestamp).toDate(), DateTime(2027, 12, 1));
      expect(Txn.fromMap('b', set.toMap()).warrantyUntil, DateTime(2027, 12, 1));
    });

    test('active until the end of its day; days left', () {
      expect(_t('a', DateTime(2026, 12, 7)).warrantyActive(_now), isTrue);
      expect(_t('a', DateTime(2026, 12, 7)).warrantyDaysLeft(_now), 0);
      expect(_t('a', DateTime(2026, 12, 6)).warrantyActive(_now), isFalse);
      expect(_t('a', DateTime(2026, 12, 20)).warrantyDaysLeft(_now), 13);
      expect(_t('a', null).warrantyDaysLeft(_now), isNull);
    });

    test('withId keeps the warranty', () => expect(_t('', DateTime(2027)).withId('new').warrantyUntil, DateTime(2027)));
  });

  test('quick chips count from the receipt date', () {
    final c = WarrantyPicker.choicesFor(DateTime(2026, 1, 31));
    expect(c.map((e) => e.$1), ['7 days', '30 days', '1 year', '2 years']);
    expect(c[0].$2, DateTime(2026, 2, 7));
    expect(c[1].$2, DateTime(2026, 3, 2));
    expect(c[2].$2, DateTime(2027, 1, 31));
    expect(c[3].$2, DateTime(2028, 1, 31));
  });

  test('badge text and the Warranty filter', () {
    expect(WarrantyTag.textOf(200), 'Warranty');
    expect(WarrantyTag.textOf(12), 'Warranty: 12 days');
    expect(WarrantyTag.textOf(0), 'Warranty ends today');
    final list = [_t('a', DateTime(2027)), _t('b', DateTime(2026, 1, 1)), _t('c', null)];
    expect(withWarranty(list, _now).map((t) => t.id), ['a']);
  });

  group('reminders', () {
    late _FakeBackend backend;
    late Reminders r;
    setUp(() {
      backend = _FakeBackend();
      r = Reminders(backend, store: DeviceStore.at(File('${Directory.systemTemp.createTempSync('keihi').path}/s.json')));
    });

    test('9:00, 7 days before the end; none once that has passed', () {
      expect(warrantyReminderTime(DateTime(2027, 1, 20), _now), DateTime(2027, 1, 13, 9));
      expect(warrantyReminderTime(DateTime(2026, 12, 10), _now), isNull);
    });

    test('ids are stable, per receipt and in the warranty range', () {
      expect(warrantyIdOf('abc'), warrantyIdOf('abc'));
      expect(warrantyIdOf('abc'), isNot(warrantyIdOf('abd')));
      expect(isWarrantyId(warrantyIdOf('xyz')), isTrue);
      expect(isWarrantyId(kBudgetIdBase | 5), isFalse);
    });

    test('set, then cleared: scheduled, then cancelled', () async {
      await r.warranty(_t('a', DateTime(2027, 6, 1)), now: _now);
      expect(backend.scheduled[warrantyIdOf('a')], DateTime(2027, 5, 25, 9));
      await r.warranty(_t('a', null), now: _now);
      expect(backend.scheduled, isEmpty);
    });

    test('deleted: cancelled', () async {
      await r.warranty(_t('a', DateTime(2027, 6, 1)), now: _now);
      await r.cancelWarranty('a');
      expect(backend.scheduled, isEmpty);
    });

    test("sync after sign-in keeps only this account's reminders; log out clears all", () async {
      await r.warranty(_t('other-account', DateTime(2027, 6, 1)), now: _now);
      await r.syncWarranties([_t('mine', DateTime(2027, 3, 1)), _t('none', null)], now: _now);
      expect(backend.scheduled.keys, [warrantyIdOf('mine')]);
      await r.clearAll();
      expect(backend.scheduled, isEmpty);
    });

    test('a budget alert notifies once per month, category and threshold', () async {
      const a80 = BudgetAlert(category: 'Food', spent: 85, limit: 100, threshold: 80);
      const a100 = BudgetAlert(category: 'Food', spent: 120, limit: 100, threshold: 100);
      await r.budgetAlert('u1', DateTime(2026, 12), a80);
      await r.budgetAlert('u1', DateTime(2026, 12), a80);
      expect(backend.shown, hasLength(1));
      await r.budgetAlert('u1', DateTime(2026, 12), a100);
      await r.budgetAlert('u2', DateTime(2026, 12), a80); // another account
      expect(backend.shown, hasLength(3));
    });
  });

  for (final b in Brightness.values) {
    testWidgets('warranty picker: chips select, Clear clears; largest text, ${b.name}', (t) async {
      DateTime? until;
      await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, b),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2.6)),
          child: StatefulBuilder(
            builder: (c, set) => Scaffold(
              body: SingleChildScrollView(
                child: WarrantyPicker(purchased: DateTime(2026, 12, 1), until: until, onChanged: (d) => set(() => until = d)),
              ),
            ),
          ),
        ),
      ));
      await t.tap(find.text('1 year'));
      await t.pump();
      expect(until, DateTime(2027, 12, 1));
      expect(find.textContaining('Until 1 Dec 2027'), findsOneWidget);
      await t.ensureVisible(find.text('Clear'));
      await t.tap(find.text('Clear'));
      await t.pump();
      expect(until, isNull);
      expect(t.takeException(), isNull);
    });
  }
}
