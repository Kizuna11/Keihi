// Tests for the "How was scanning?" sheet: it shows on a tester's 3rd saved scan only, a face sends a Scanning quick
// feedback, and Maybe later sends nothing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/user_testing_text.dart';
import 'package:keihi/screens/testing/scan_prompt.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/user_testing.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  late List<Map<String, dynamic>> sent;
  final nav = GlobalKey<NavigatorState>();

  Future<void> pumpApp(WidgetTester t) => t.pumpWidget(MaterialApp(
        navigatorKey: nav,
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: const Scaffold(body: SizedBox()),
      ));

  setUp(() async {
    sent = [];
    UserTesting.instance = UserTesting(store: DeviceStore.memory(), deviceModel: () async => 'X', send: (d) async => sent.add(d));
    await UserTesting.instance.giveConsent();
    await UserTesting.instance.setCode('P01');
  });

  testWidgets('shows after the 3rd saved scan; a face sends a Scanning rating', (t) async {
    await pumpApp(t);
    for (var i = 0; i < 2; i++) {
      await t.runAsync(() async => afterScanSaved(nav.currentState!, wait: Duration.zero));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pumpAndSettle();
      expect(find.text(UtText.scanPromptTitle), findsNothing);
    }
    await t.runAsync(() async => afterScanSaved(nav.currentState!, wait: Duration.zero));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpAndSettle();
    expect(find.text(UtText.scanPromptTitle), findsOneWidget);
    expect(find.text(UtText.maybeLater), findsOneWidget);
    await t.tap(find.bySemanticsLabel(UtText.quickFaces[4]));
    await t.pumpAndSettle();
    // The send started in real async time (see afterScanSaved above): let it finish.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pumpAndSettle();
    expect(find.text(UtText.scanPromptTitle), findsNothing);
    expect(sent.single['category'], 'scanning');
    expect(sent.single['source'], 'scanPrompt');
    expect(sent.single['rating'], 5);
  });

  testWidgets('Maybe later closes it and sends nothing', (t) async {
    await pumpApp(t);
    showScanPrompt(nav.currentContext!);
    await t.pumpAndSettle();
    await t.tap(find.text(UtText.maybeLater));
    await t.pumpAndSettle();
    expect(find.text(UtText.scanPromptTitle), findsNothing);
    expect(sent, isEmpty);
  });
}
