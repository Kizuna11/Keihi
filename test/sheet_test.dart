// Widget tests for the bottom sheets: same results as the old dialogs, blur behind, keyboard and dark mode.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/dialogs.dart';
import 'package:keihi/widgets/month_bar.dart';

void main() {
  testWidgets('confirm: the confirm button gives true, Cancel gives false', (t) async {
    bool? result;
    Future<void> open() async {
      await t.pumpWidget(MaterialApp(
          theme: keihiTheme(KeihiColors.yellow, Brightness.light),
          home: Builder(
              builder: (c) => TextButton(
                  onPressed: () async => result =
                      await confirmDialog(c, title: 'Delete transaction?', confirmLabel: 'Delete', destructive: true),
                  child: const Text('open')))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    await open();
    expect(find.text('Delete transaction?'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget); // the light blur behind the sheet
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(result, isTrue);

    await open();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('new category: returns the existing spelling, with the keyboard open', (t) async {
    String? name;
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(viewInsets: const EdgeInsets.only(bottom: 300)), child: child!),
      home: Builder(
          builder: (c) => TextButton(
              onPressed: () async => name = await askCategory(c, ['Groceries']), child: const Text('open'))),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.enterText(find.byType(TextField), 'groceries');
    await t.tap(find.text('Add'));
    await t.pumpAndSettle();
    expect(name, 'Groceries');
  });

  testWidgets('month picker: picks a month; dark mode at the largest font size fits', (t) async {
    DateTime? picked;
    await t.pumpWidget(MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.dark),
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
      home: Builder(
          builder: (c) => TextButton(
              onPressed: () async => picked = await pickMonth(c, DateTime(2024, 5), allowAll: true),
              child: const Text('open'))),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('2024'), findsOneWidget);
    await t.tap(find.text('Mar'));
    await t.pumpAndSettle();
    expect(picked, DateTime(2024, 3));
  });

  testWidgets('month picker: All time gives DateTime(0)', (t) async {
    DateTime? picked;
    await t.pumpWidget(MaterialApp(
      home: Builder(
          builder: (c) => TextButton(
              onPressed: () async => picked = await pickMonth(c, null, allowAll: true), child: const Text('open'))),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('All time'));
    await t.pumpAndSettle();
    expect(picked, DateTime(0));
  });
}
