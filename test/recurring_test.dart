// Tests for monthly bill suggestions: 3 months in a row, amount within 10%, day within 5, store key matching, already added, dismissed and snoozed, the draft, the reminder day, and the card.
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/ledger/recurring_card.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/recurring.dart';
import 'package:keihi/services/reminders.dart';
import 'package:keihi/theme/keihi_theme.dart';

final _now = DateTime(2026, 12, 8, 10);
Txn _t(String store, double amount, DateTime date, {String category = 'Bills'}) =>
    Txn(store: store, amount: amount, date: date, category: category, payment: 'Card');

/// Unifi on about the 5th of Sep, Oct and Nov, with small changes in amount and day.
final _unifi = [
  _t('Unifi', 129, DateTime(2026, 9, 5)),
  _t('UNIFI.', 135, DateTime(2026, 10, 8)),
  _t('unifi', 131, DateTime(2026, 11, 4)),
];

class _Backend implements NotificationBackend {
  final scheduled = <int, DateTime>{};
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> showNow(int id, String title, String body) async {}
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

void main() {
  test('three months in a row, the same store written differently: a monthly bill', () {
    final b = recurringBills(_unifi, _now).single;
    expect(b.key, 'unifi');
    expect(b.store, 'unifi', reason: "last month's spelling");
    expect(b.months, 3);
    expect(b.amount, closeTo(131.67, 0.01));
    expect(b.day, 6);
    expect(b.category, 'Bills');
  });

  test('only two months: not yet', () {
    expect(recurringBills(_unifi.skip(1), _now), isEmpty);
  });

  test('a month missing in between breaks the run', () {
    expect(
        recurringBills([
          _t('Unifi', 129, DateTime(2026, 8, 5)),
          _t('Unifi', 129, DateTime(2026, 9, 5)),
          _t('Unifi', 129, DateTime(2026, 11, 5)),
        ], _now),
        isEmpty);
  });

  test('the run must reach last month', () {
    expect(recurringBills(_unifi.take(2).followedBy([_t('Unifi', 129, DateTime(2026, 8, 5))]), _now), isEmpty);
  });

  test('more than 10% apart, or more than 5 days apart: not the same bill', () {
    expect(recurringBills([..._unifi.take(2), _t('Unifi', 150, DateTime(2026, 11, 4))], _now), isEmpty,
        reason: '150 is more than 10% from 131');
    expect(recurringBills([..._unifi.take(2), _t('Unifi', 131, DateTime(2026, 11, 15))], _now), isEmpty,
        reason: 'the 15th is too far from the 8th');
  });

  test('already added this month: no suggestion', () {
    expect(recurringBills([..._unifi, _t('Unifi', 130, DateTime(2026, 12, 2))], _now), isEmpty);
    // Something else at the same store this month doesn't count.
    expect(recurringBills([..._unifi, _t('Unifi', 20, DateTime(2026, 12, 2))], _now), hasLength(1));
  });

  test('other receipts at the store do not break the run', () {
    final b = recurringBills([..._unifi, _t('Unifi', 9.9, DateTime(2026, 10, 20))], _now);
    expect(b.single.months, 3);
  });

  test('the card: due within 5 days or past due; not when closed this month or marked "Not recurring"', () {
    expect(recurringSuggestion(_unifi, _now, const {}, '2026-12')?.key, 'unifi');
    expect(recurringSuggestion(_unifi, DateTime(2026, 12, 1), const {}, '2026-12')?.key, 'unifi', reason: 'the 6th is 5 days away');
    final late = [
      _t('Gym', 99, DateTime(2026, 9, 25)),
      _t('Gym', 99, DateTime(2026, 10, 25)),
      _t('Gym', 99, DateTime(2026, 11, 25)),
    ];
    expect(recurringSuggestion(late, _now, const {}, '2026-12'), isNull, reason: 'the 25th is still far off');
    expect(recurringSuggestion(_unifi, _now, const {'unifi': {'snoozedMonth': '2026-12'}}, '2026-12'), isNull);
    expect(recurringSuggestion(_unifi, _now, const {'unifi': {'snoozedMonth': '2026-11'}}, '2026-12'), isNotNull);
    expect(recurringSuggestion(_unifi, _now, const {'unifi': {'notRecurring': true}}, '2026-12'), isNull);
  });

  test('"Add for this month" is a draft with source recurring, never saved by itself', () {
    final d = recurringBills(_unifi, _now).single.draftFor(_now);
    expect(d.id, isNull);
    expect(d.store, 'unifi');
    expect(d.amount, 131.67);
    expect(d.date, DateTime(2026, 12, 6).isAfter(_now) ? DateTime(2026, 12, 8) : DateTime(2026, 12, 6));
    expect(d.source, 'recurring');
    expect(d.isManual, isTrue);
    expect(d.payment, 'Card');
    // Read back after saving: 'recurring' is kept.
    final m = {...d.toMap()};
    expect(Txn.fromMap('x', m).source, 'recurring');
    expect(m['date'], isA<Timestamp>());
  });

  test('a bill on the 31st is dated the 30th in a 30-day month', () {
    const b = RecurringBill(key: 'k', store: 'S', category: 'Bills', payment: '', amount: 10, day: 31, months: 3);
    expect(b.dateIn(DateTime(2026, 11, 30, 20)), DateTime(2026, 11, 30));
  });

  test('ordinals', () {
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 28].map(ordinal).join(' '), '1st 2nd 3rd 4th 11th 12th 13th 21st 22nd 23rd 28th');
  });

  group('Remind me monthly', () {
    late _Backend backend;
    late Reminders r;
    final bill = recurringBills(_unifi, _now).single;
    setUp(() {
      backend = _Backend();
      r = Reminders(backend, store: DeviceStore.at(File('${Directory.systemTemp.createTempSync('keihi_rec').path}/s.json')));
    });

    test('day 29 to 31 is reminded on the 28th; the first one this month or next', () {
      expect(monthlyReminderDay(31), 28);
      expect(monthlyReminderStart(6, _now), DateTime(2026, 12, 6 + 0, 9).isAfter(_now) ? DateTime(2026, 12, 6, 9) : DateTime(2027, 1, 6, 9));
      expect(monthlyReminderStart(5, _now), DateTime(2027, 1, 5, 9));
      expect(monthlyReminderStart(20, _now), DateTime(2026, 12, 20, 9));
    });

    test('kept per account on this phone, put back after sign-in, gone when stopped', () async {
      await r.remindMonthly('u1', bill, now: _now);
      expect(await r.hasMonthly('u1', 'unifi'), isTrue);
      expect(await r.hasMonthly('u2', 'unifi'), isFalse, reason: 'another account');
      expect(backend.scheduled.keys, [monthlyIdOf('unifi')]);
      await r.clearAll(); // logging out
      await r.syncMonthly('u2', now: _now);
      expect(backend.scheduled, isEmpty, reason: "the other account's reminders don't come back for u2");
      await r.syncMonthly('u1', now: _now);
      expect(backend.scheduled.keys, [monthlyIdOf('unifi')]);
      await r.stopMonthly('u1', 'unifi');
      expect(backend.scheduled, isEmpty);
      expect(await r.hasMonthly('u1', 'unifi'), isFalse);
    });

    test('warranty sync leaves monthly reminders alone', () async {
      await r.remindMonthly('u1', bill, now: _now);
      await r.syncWarranties(const []);
      expect(backend.scheduled.keys, [monthlyIdOf('unifi')]);
      expect(isWarrantyId(monthlyIdOf('unifi')), isFalse);
    });
  });

  for (final b in Brightness.values) {
    testWidgets('card, ${b.name}, largest text: the title, three actions, no overflow', (t) async {
      final bill = recurringBills(_unifi, _now).single;
      var added = 0;
      await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, b),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2), disableAnimations: true),
          child: Scaffold(
              body: SingleChildScrollView(
                  child: RecurringCard(
                      bill: bill,
                      reminderOn: false,
                      onAdd: () => added++,
                      onRemind: () {},
                      onNotRecurring: () {},
                      onClose: () {}))),
        ),
      ));
      expect(t.takeException(), isNull);
      expect(find.text('Looks like a monthly bill: unifi, about RM 131.67'), findsOneWidget);
      for (final s in ['Not recurring', 'Remind me monthly', 'Add for this month']) {
        expect(find.text(s), findsOneWidget);
        expect(t.getSize(find.ancestor(of: find.text(s), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))).height,
            greaterThanOrEqualTo(48));
      }
      await t.tap(find.text('Add for this month'));
      expect(added, 1);
    });
  }
}
