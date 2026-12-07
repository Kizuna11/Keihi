// Streaks and badges: the streak (gaps, the grace day, no data), each badge's rule, the Profile card, and the once-only "unlocked" moment.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/memory/store_memory.dart';
import 'package:keihi/models/badges.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/streak_badges_card.dart';

Txn _t(DateTime d, {double a = 10, String source = 'scan', List<TxnItem> items = const []}) =>
    Txn(store: 'MYDIN', amount: a, date: d, category: 'Food', source: source, items: items);

final _now = DateTime(2026, 12, 8, 15);
List<Txn> _days(DateTime last, int n) => [for (var i = 0; i < n; i++) _t(last.subtract(Duration(days: i)))];

bool _has(List<KeihiBadge> b, BadgeId id) => b.firstWhere((x) => x.id == id).unlocked;

List<KeihiBadge> _badges(List<Txn> all, {List<StoreMemory> stores = const [], double budget = 0}) =>
    badgesFor(all: all, stores: stores, monthlyBudget: budget, now: _now);

void main() {
  group('streak', () {
    test('no data: 0', () {
      expect(receiptStreak(const [], _now), 0);
      expect(longestStreak(const []), 0);
    });

    test('ending today; two receipts on one day count once', () {
      expect(receiptStreak([..._days(DateTime(2026, 12, 8), 3), _t(DateTime(2026, 12, 8, 9))], _now), 3);
    });

    test('grace day: no receipt yet today keeps yesterday\'s streak', () {
      expect(receiptStreak(_days(DateTime(2026, 12, 7), 4), _now), 4);
    });

    test('a missed day breaks it', () {
      expect(receiptStreak(_days(DateTime(2026, 12, 6), 4), _now), 0, reason: 'nothing yesterday or today');
      final gap = [..._days(DateTime(2026, 12, 8), 2), ..._days(DateTime(2026, 12, 5), 5)];
      expect(receiptStreak(gap, _now), 2);
      expect(longestStreak(gap), 5);
    });

    test('across a month end', () {
      expect(longestStreak(_days(DateTime(2026, 12, 2), 7)), 7);
    });
  });

  group('badges', () {
    test('no data: all six locked, with hints', () {
      final b = _badges(const []);
      expect(b.map((x) => x.title), ['First scan', '7-day streak', '30 receipts', 'Tax relief finder', 'Under budget', 'Store teacher']);
      expect(b.where((x) => x.unlocked), isEmpty);
      expect(b.every((x) => x.hint.isNotEmpty), isTrue);
      expect(b[2].hint, contains('0 so far'));
    });

    test('First scan needs a scanned receipt, not a typed-in one', () {
      expect(_has(_badges([_t(_now, source: 'manual')]), BadgeId.firstScan), isFalse);
      expect(_has(_badges([_t(_now, source: 'manual'), _t(_now)]), BadgeId.firstScan), isTrue);
    });

    test('7-day streak: any run of 7, even an old one', () {
      expect(_has(_badges(_days(DateTime(2026, 12, 8), 6)), BadgeId.streak7), isFalse);
      expect(_has(_badges(_days(DateTime(2026, 6, 10), 7)), BadgeId.streak7), isTrue);
    });

    test('30 receipts', () {
      expect(_has(_badges(List.generate(29, (_) => _t(_now))), BadgeId.receipts30), isFalse);
      expect(_has(_badges(List.generate(30, (_) => _t(_now))), BadgeId.receipts30), isTrue);
    });

    test('Tax relief finder: the first tax-tagged item', () {
      expect(_has(_badges([_t(_now, items: const [TxnItem(name: 'Rice', price: 10)])]), BadgeId.reliefFinder), isFalse);
      expect(
          _has(_badges([_t(_now, items: const [TxnItem(name: 'Book', price: 10, relief: 'Lifestyle')])]),
              BadgeId.reliefFinder),
          isTrue);
    });

    test('Under budget: a finished month within the budget; not this month, not without a budget', () {
      final nov = [_t(DateTime(2026, 11, 3), a: 300), _t(DateTime(2026, 11, 20), a: 200)];
      expect(_has(_badges(nov, budget: 500), BadgeId.underBudget), isTrue);
      expect(_has(_badges(nov, budget: 400), BadgeId.underBudget), isFalse, reason: 'over');
      expect(_has(_badges(nov), BadgeId.underBudget), isFalse, reason: 'no budget set');
      expect(_has(_badges([_t(DateTime(2026, 12, 1), a: 5)], budget: 500), BadgeId.underBudget), isFalse,
          reason: 'December is not over');
    });

    test('Store teacher: 5 learned stores, duplicates counted once', () {
      List<StoreMemory> s(int n) => [for (var i = 0; i < n; i++) StoreMemory(key: 'store$i', from: 'Store $i', scans: 1)];
      expect(_has(_badges(const [], stores: s(4)), BadgeId.storeTeacher), isFalse);
      expect(_has(_badges(const [], stores: s(5)), BadgeId.storeTeacher), isTrue);
    });

    test('newly unlocked: only unlocked ones not shown before', () {
      final b = _badges([_t(_now, items: const [TxnItem(name: 'Book', price: 10, relief: 'Lifestyle')])]);
      expect(newlyUnlocked(b, {}).map((x) => x.id), [BadgeId.firstScan, BadgeId.reliefFinder]);
      expect(newlyUnlocked(b, {'firstScan'}).map((x) => x.id), [BadgeId.reliefFinder]);
      expect(newlyUnlocked(b, {'firstScan', 'reliefFinder'}), isEmpty);
    });
  });

  Widget card(List<KeihiBadge> b, DeviceStore store,
          {int streak = 3, bool ready = true, bool reduce = false, Brightness br = Brightness.light, double scale = 1}) =>
      MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, br),
        builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
                size: const Size(360, 780), disableAnimations: reduce, textScaler: TextScaler.linear(scale)),
            child: child!),
        home: Scaffold(
          body: ListView(children: [
            StreakBadgesCard(streak: streak, best: 5, badges: b, ready: ready, seenKey: 'badgesSeen:u1', store: store),
          ]),
        ),
      );

  testWidgets('the card: streak, count, locked badges greyed with a hint, a tap tells how', (t) async {
    final store = DeviceStore.memory();
    await store.set('badgesSeen:u1', ['firstScan']);
    await t.pumpWidget(card(_badges([_t(_now)]), store));
    await t.pumpAndSettle();
    expect(find.text('3-day streak'), findsOneWidget);
    expect(find.text('Best so far: 5 days'), findsOneWidget);
    expect(find.text('1 of 6 badges'), findsOneWidget);
    expect(find.bySemanticsLabel('First scan, unlocked'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Store teacher, locked\. Teach Keihi 5 stores')), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsNWidgets(5));
    expect(find.text('Badge unlocked'), findsNothing, reason: 'already celebrated');
    await t.tap(find.text('30 receipts'));
    await t.pump();
    expect(find.text('30 receipts: Save 30 receipts (1 so far)'), findsOneWidget);
    expect(t.getSize(find.byType(BadgeTile).first).height, greaterThanOrEqualTo(48));
  });

  testWidgets('just unlocked: shown once per badge, remembered on the phone', (t) async {
    final store = DeviceStore.memory();
    final b = _badges([_t(_now)]);
    await t.pumpWidget(card(b, store, ready: false));
    await t.pumpAndSettle();
    expect(find.text('Badge unlocked'), findsNothing, reason: 'nothing while data loads');
    await t.pumpWidget(card(b, store));
    await t.pumpAndSettle();
    expect(find.text('Badge unlocked'), findsOneWidget);
    expect(await store.get<List<dynamic>>('badgesSeen:u1'), ['firstScan']);
    await t.tap(find.text('Nice'));
    await t.pumpAndSettle();
    // A fresh card (next visit): not again.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(card(b, store));
    await t.pumpAndSettle();
    expect(find.text('Badge unlocked'), findsNothing);
  });

  testWidgets('hidden tab: no celebration until it shows', (t) async {
    final store = DeviceStore.memory();
    final b = _badges([_t(_now)]);
    Widget app(bool on) => TickerMode(enabled: on, child: card(b, store));
    await t.pumpWidget(app(false));
    await t.pumpAndSettle();
    expect(find.text('Badge unlocked'), findsNothing);
    await t.pumpWidget(app(true));
    await t.pumpAndSettle();
    expect(find.text('Badge unlocked'), findsOneWidget);
  });

  for (final br in Brightness.values) {
    testWidgets('largest text, ${br.name}, reduce animations: no overflow, nothing keeps running', (t) async {
      final store = DeviceStore.memory();
      final b = _badges([
        ..._days(DateTime(2026, 12, 8), 7),
        _t(_now, items: const [TxnItem(name: 'Book', price: 10, relief: 'Lifestyle')]),
      ]);
      await t.pumpWidget(card(b, store, streak: 0, reduce: true, br: br, scale: 2));
      await t.pumpAndSettle(); // only the dialog's own route fade; it would time out if anything looped
      expect(t.takeException(), isNull);
      expect(find.text('3 badges unlocked'), findsOneWidget);
      expect(t.hasRunningAnimations, isFalse);
      await t.tap(find.text('Nice'));
      await t.pumpAndSettle();
      expect(find.text('No streak yet'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
