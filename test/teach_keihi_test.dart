// Widget tests for Teach Keihi: the store sheet (category with and without past receipts, rename, forget with Undo), the Manage screen (duplicates, Merge, Not the same, Needs attention, search, swipe with Undo), grouped Profile chips, dark mode and the largest text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/memory/store_groups.dart';
import 'package:keihi/memory/store_memory.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/profile/learned_stores_page.dart';
import 'package:keihi/screens/profile/store_sheet.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/learned_chips.dart';

class _Calls {
  final updates = <Map<String, Map<String, dynamic>>>[];
  final merges = <(String, Map<String, dynamic>, List<String>)>[];
  final forgot = <List<String>>[];
  final restored = <Map<String, Map<String, dynamic>>>[];
  final recategorized = <(List<String>, String)>[];
  final notSame = <(List<String>, List<String>)>[];

  late final actions = StoreActions(
    update: (m) async => updates.add(m),
    merge: (k, u, d) async => merges.add((k, u, d)),
    forget: (keys) async {
      forgot.add(keys);
      return {for (final k in keys) k: {'from': k}};
    },
    restore: (m) async => restored.add(m),
    setCategory: (ids, c) async => recategorized.add((ids, c)),
    notSame: (a, b) async => notSame.add((a, b)),
  );
}

final _stores = [
  const StoreMemory(key: 'mrdiy', from: 'Mr DIY', category: 'Others', scans: 3),
  const StoreMemory(key: 'mrdiyhsdnbhd', from: 'MR. D.I.Y,(H) SDN. BHD,', scans: 1),
  const StoreMemory(key: 'freshchoice', from: 'Fresh Choice', category: 'Groceries', scans: 2),
  const StoreMemory(key: 'freshcoice', from: 'Fresh coicE', scans: 1),
  const StoreMemory(key: 'kfc', from: 'KFC'),
];
final _txns = [
  Txn(id: 't1', store: 'MR. D.I.Y,(H) SDN. BHD,', amount: 12, date: DateTime(2026, 11, 2), category: 'Others'),
  Txn(id: 't2', store: 'Mr DIY', amount: 8, date: DateTime(2026, 12, 3), category: 'Others'),
  Txn(id: 't3', store: 'Tesco', amount: 30, date: DateTime(2026, 12, 4), category: 'Others'),
];

Widget _app(Widget home, {double scale = 1, Brightness b = Brightness.light}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale), disableAnimations: true),
        child: home,
      ),
    );

/// A page with a button that opens the sheet for Mr DIY.
Widget _sheetHost(_Calls calls, {double scale = 1, Brightness b = Brightness.light}) {
  final groups = groupStores(_stores);
  final diy = groups.firstWhere((g) => g.key == 'mr diy');
  return _app(
      Scaffold(
        body: Builder(
          builder: (c) => Center(
            child: TextButton(
              onPressed: () => showStoreSheet(c,
                  group: diy, all: groups, txns: _txns, categories: kCategories, actions: calls.actions),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      scale: scale,
      b: b);
}

Future<void> _openSheet(WidgetTester t) async {
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('sheet: name, usage and the sentence about next time', (t) async {
    await t.pumpWidget(_sheetHost(_Calls()));
    await _openSheet(t);
    expect(find.text('Mr DIY'), findsOneWidget);
    expect(find.text('Used in 2 receipts, last seen 3 Dec 2026'), findsOneWidget);
    expect(find.text('Next time Keihi sees this store, it will file it under Others.'), findsOneWidget);
    expect(find.textContaining('MR. D.I.Y,(H) SDN. BHD,'), findsOneWidget, reason: 'the other spelling');
  });

  testWidgets('category change without "update past receipts": only the learned store changes', (t) async {
    final calls = _Calls();
    await t.pumpWidget(_sheetHost(calls));
    await _openSheet(t);
    await t.tap(find.widgetWithText(ChoiceChip, 'Shopping'));
    await t.pumpAndSettle();
    expect(find.text('Next time Keihi sees this store, it will file it under Shopping.'), findsOneWidget);
    final sw = t.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(sw.value, isFalse, reason: 'off by default');
    expect(find.text('Also update 2 past receipts'), findsOneWidget);
    await t.tap(find.text('Save category'));
    await t.pumpAndSettle();
    expect(calls.updates.single, {
      'mrdiy': {'category': 'Shopping'},
      'mrdiyhsdnbhd': {'category': 'Shopping'},
    });
    expect(calls.recategorized, isEmpty);
  });

  testWidgets('category change with "update past receipts": a confirm with the count, then only those receipts', (t) async {
    final calls = _Calls();
    await t.pumpWidget(_sheetHost(calls));
    await _openSheet(t);
    await t.tap(find.widgetWithText(ChoiceChip, 'Shopping'));
    await t.pumpAndSettle();
    await t.tap(find.byType(SwitchListTile));
    await t.pumpAndSettle();
    await t.tap(find.text('Save category'));
    await t.pumpAndSettle();
    expect(find.text('Update 2 past receipts?'), findsOneWidget);
    expect(find.textContaining('totals by category will change'), findsOneWidget);
    expect(calls.updates, isEmpty, reason: 'nothing changes before the confirm');
    await t.tap(find.text('Update'));
    await t.pumpAndSettle();
    expect(calls.recategorized.single.$1, ['t1', 't2'], reason: "Tesco's receipt is not touched");
    expect(calls.recategorized.single.$2, 'Shopping');
  });

  testWidgets('rename keeps the old spelling as an alias', (t) async {
    final calls = _Calls();
    await t.pumpWidget(_sheetHost(calls));
    await _openSheet(t);
    await t.tap(find.text('Rename'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Store name'), 'MR DIY');
    await t.tap(find.widgetWithText(FilledButton, 'Rename'));
    await t.pumpAndSettle();
    expect(calls.updates.single['mrdiyhsdnbhd']!['to'], 'MR DIY');
    expect(calls.updates.single['mrdiyhsdnbhd']!['aliases'], contains('MR. D.I.Y,(H) SDN. BHD,'));
  });

  testWidgets('forget this store, then Undo', (t) async {
    final calls = _Calls();
    await t.pumpWidget(_sheetHost(calls));
    await _openSheet(t);
    await t.scrollUntilVisible(find.text('Forget this store'), 100, scrollable: find.byType(Scrollable).last);
    await t.tap(find.text('Forget this store'));
    await t.pumpAndSettle();
    expect(calls.forgot.single, ['mrdiy', 'mrdiyhsdnbhd']);
    expect(find.text('Forgot Mr DIY. Your receipts are not changed.'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(calls.restored.single.keys, ['mrdiy', 'mrdiyhsdnbhd']);
  });

  Widget manage(_Calls calls, {double scale = 1, Brightness b = Brightness.light}) => _app(
      ManageStoresView(
          stores: _stores, txns: _txns, categories: kCategories, onForgetAll: () async {}, actions: calls.actions),
      scale: scale,
      b: b);

  testWidgets('Manage: possible duplicates with Merge (confirmed) and Not the same', (t) async {
    final calls = _Calls();
    await t.pumpWidget(manage(calls));
    expect(find.text('2 possible duplicates'), findsOneWidget);
    await t.tap(find.text('2 possible duplicates'));
    await t.pumpAndSettle();
    expect(find.text('Mr DIY is saved 2 times'), findsOneWidget);
    expect(find.text('"Fresh coicE" looks like "Fresh Choice"'), findsOneWidget);
    await t.tap(find.text('Not the same'));
    await t.pumpAndSettle();
    expect(calls.notSame.single.$1, ['freshchoice']);
    expect(calls.notSame.single.$2, ['freshcoice']);
    await t.tap(find.text('Merge').first);
    await t.pumpAndSettle();
    expect(find.text('Merge Mr DIY?'), findsOneWidget);
    expect(calls.merges, isEmpty, reason: 'never without the confirm');
    await t.tap(find.widgetWithText(FilledButton, 'Merge').last);
    await t.pumpAndSettle();
    expect(calls.merges.single.$1, 'mrdiy');
    expect(calls.merges.single.$3, ['mrdiyhsdnbhd']);
  });

  testWidgets('Manage: Needs attention and search', (t) async {
    await t.pumpWidget(manage(_Calls()));
    expect(find.text('Needs attention (4)'), findsOneWidget,
        reason: 'Mr DIY (twice, Others), Fresh Choice and Fresh coicE (look the same), KFC (no category)');
    await t.tap(find.text('Needs attention (4)'));
    await t.pumpAndSettle();
    expect(find.text('KFC'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'fresh');
    await t.pumpAndSettle();
    expect(find.text('KFC'), findsNothing);
    expect(find.text('Fresh Choice'), findsOneWidget);
  });

  testWidgets('Manage: swipe to forget, with Undo', (t) async {
    final calls = _Calls();
    await t.pumpWidget(manage(calls));
    await t.scrollUntilVisible(find.text('KFC'), 100, scrollable: find.byType(Scrollable).first);
    await t.drag(find.text('KFC'), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect(calls.forgot.single, ['kfc']);
    expect(find.text('KFC'), findsNothing);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(calls.restored.single.keys, ['kfc']);
    expect(find.text('KFC'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    testWidgets('Manage and the sheet, ${b.name}, largest text: no overflow', (t) async {
      await t.pumpWidget(manage(_Calls(), scale: 2, b: b));
      await t.tap(find.textContaining('possible duplicates'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_sheetHost(_Calls(), scale: 2, b: b));
      await _openSheet(t);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Profile chips: duplicates are one chip, with the category; a tap opens the store', (t) async {
    StoreGroup? opened;
    await t.pumpWidget(_app(Scaffold(
        body: SingleChildScrollView(
            child: LearnedChips(LearnedSummary.of(_stores, const [], DateTime(2026, 12, 8)), onStore: (g) => opened = g)))));
    expect(find.text('Mr DIY → Others'), findsOneWidget);
    expect(find.textContaining('SDN. BHD'), findsNothing, reason: 'grouped into Mr DIY');
    expect(find.text('Fresh Choice → Groceries'), findsOneWidget);
    expect(find.text('Fresh coicE · No category'), findsOneWidget, reason: 'similar, but only merged by the user');
    expect(find.text('KFC · No category'), findsOneWidget);
    expect(t.getSize(find.widgetWithText(ActionChip, 'KFC · No category')).height, greaterThanOrEqualTo(48));
    await t.tap(find.text('Mr DIY → Others'));
    expect(opened?.keys, ['mrdiy', 'mrdiyhsdnbhd']);
  });
}
