// Tests for the Profile tab: the header, the stats card, no "What Keihi has learned" section (Learned stores is in
// Settings), nothing that now lives in Settings, different accounts showing different data, and the largest text size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/memory/store_memory.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/profile/profile_page.dart';
import 'package:keihi/screens/profile/profile_sections.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/floating_nav.dart';
import 'package:keihi/widgets/profile_stats.dart';

final _now = DateTime.now();
List<Txn> _txnsA() => [
      Txn(store: 'MPH', amount: 80, date: _now, category: 'Shopping', items: const [
        TxnItem(name: 'Novel', price: 45.9, relief: 'Lifestyle'),
        TxnItem(name: 'Pen', price: 4.1, relief: 'Lifestyle'),
      ]),
      Txn(store: 'Shell', amount: 50, date: _now, category: 'Transport', items: const [
        TxnItem(name: 'Racket', price: 50, relief: 'Sports'),
      ]),
      Txn(store: 'Old', amount: 999, date: DateTime(_now.year - 1, 6, 1), category: 'Food', items: const [
        TxnItem(name: 'Book', price: 99, relief: 'Lifestyle'),
      ]),
    ];
const _storesA = [
  StoreMemory(key: 'mph', from: 'MPH BOOKSTORES', category: 'Shopping', scans: 2),
  StoreMemory(key: 'shell', from: 'SHELL', to: 'Shell Jalan Ampang', category: 'Transport', scans: 5),
];

Widget _wrap(Widget w, {double scale = 1, Color accent = KeihiColors.yellow, Brightness b = Brightness.light}) =>
    MaterialApp(
      theme: keihiTheme(accent, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: w),
      ),
    );

ProfileView _view({Map<String, dynamic> profile = const {'name': 'Aina', 'monthlyBudget': 260}, List<Txn>? txns, List<StoreMemory> stores = _storesA}) =>
    ProfileView(profile: profile, txns: txns ?? _txnsA(), stores: stores, email: 'aina@example.com', onEdit: () {});

void main() {
  testWidgets('header, stats card, then Streak and badges: no learned section, no Manage, no Top categories', (t) async {
    await t.pumpWidget(_wrap(_view()));
    expect(find.text('Aina'), findsOneWidget);
    expect(find.text('@aina · Keihi user'), findsOneWidget);
    for (final l in ['Receipts this month', 'Tax relief items this year', 'Total tracked this month']) {
      expect(find.text(l), findsOneWidget);
    }
    for (final gone in ['WHAT KEIHI HAS LEARNED', 'Manage', 'Learned stores', 'Top categories', 'Tax relief found']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.textContaining('→'), findsNothing, reason: 'no store chips');
    expect(find.text('See all'), findsNothing);
    // The next card follows the stats row with the usual gap between sections.
    final stats = t.getRect(find.byType(ProfileStatsRow));
    final next = t.getRect(find.text('STREAK AND BADGES'));
    expect(next.top - stats.bottom, inInclusiveRange(Space.l, Space.l + Space.s));
  });

  testWidgets('the last card clears the floating navigation', (t) async {
    await t.pumpWidget(_wrap(_view()));
    final list = t.widget<ListView>(find.byType(ListView).first);
    expect(list.padding!.resolve(TextDirection.ltr).bottom, navBottomInset(t.element(find.byType(ProfileView))));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('at scroll position zero the avatar and its arc are fully below the app bar (text x$scale)', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: MediaQuery(
          data: MediaQueryData(
              size: const Size(360, 780), padding: const EdgeInsets.only(top: 32), textScaler: TextScaler.linear(scale)),
          child: Scaffold(appBar: AppBar(title: const Text('Profile')), body: _view()),
        ),
      ));
      await t.pumpAndSettle();
      final bar = t.getRect(find.byType(AppBar));
      final ring = t.getRect(find.byType(CircularProgressIndicator));
      expect(ring.top, greaterThanOrEqualTo(bar.bottom + 16));
      expect(t.getRect(find.byType(CircleAvatar).first).top, greaterThan(ring.top));
    });
  }

  testWidgets('nothing saved yet: the same layout, no learned section', (t) async {
    await t.pumpWidget(_wrap(_view(txns: const [], stores: const [])));
    await t.scrollUntilVisible(find.text('Monthly recap'), 150);
    expect(find.textContaining('Nothing learned yet'), findsNothing);
    expect(find.text('No streak yet'), findsOneWidget);
  });

  testWidgets('no duplicates of Settings on Profile', (t) async {
    await t.pumpWidget(_wrap(_view()));
    await t.scrollUntilVisible(find.text('Monthly recap'), 150);
    for (final s in ['Learned stores', 'Manage', 'Appearance', 'Privacy', 'Show intro again', 'Log out', 'Delete account', 'Categories', 'Details', 'Change password']) {
      expect(find.text(s), findsNothing, reason: s);
    }
  });

  testWidgets('the avatar is one button: edit details, name and budget used', (t) async {
    final handle = t.ensureSemantics();
    var edits = 0;
    await t.pumpWidget(_wrap(ProfileHeader(
        profile: const {'name': 'Aina'}, email: 'aina@example.com', spent: 130, budget: 260, onEdit: () => edits++)));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel("Edit details. Aina. 50% of this month's budget used"), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.tap(find.text('Aina'));
    expect(edits, 1);
    expect(t.getSize(find.byType(InkWell)).height, greaterThanOrEqualTo(48));
    handle.dispose();
  });

  testWidgets('no budget: no arc', (t) async {
    await t.pumpWidget(_wrap(ProfileHeader(profile: const {'name': 'Aina'}, spent: 10, budget: 0, onEdit: () {})));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a second account shows its own stats', (t) async {
    await t.pumpWidget(_wrap(_view()));
    expect(find.bySemanticsLabel('Receipts this month: 2'), findsOneWidget);
    await t.pumpWidget(_wrap(_view(
        profile: const {'name': 'Ben'},
        txns: [Txn(store: 'Tesco', amount: 12, date: _now, category: 'Food')],
        stores: const [StoreMemory(key: 'tesco', from: 'TESCO', category: 'Food')])));
    expect(find.text('Ben'), findsOneWidget);
    expect(find.text('Aina'), findsNothing);
    expect(find.bySemanticsLabel('Receipts this month: 1'), findsOneWidget);
  });

  testWidgets('largest text, every accent, light and dark: no overflow', (t) async {
    for (final accent in kThemeColors.values) {
      for (final b in Brightness.values) {
        await t.pumpWidget(_wrap(_view(), scale: 2.6, accent: accent, b: b));
        await t.scrollUntilVisible(find.text('Monthly recap'), 150);
        expect(t.takeException(), isNull);
      }
    }
  });
}
