// PSM2 functional (F01 to F30) and performance tests on the phone; results go to integration_test/results/ (see docs/testing.md).
import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/budgets.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/models/user_testing.dart';
import 'package:keihi/models/user_testing_text.dart';
import 'package:keihi/screens/ask/ask_keihi_page.dart';
import 'package:keihi/screens/auth/login_screen.dart';
import 'package:keihi/screens/converter/converter_page.dart';
import 'package:keihi/screens/home_shell.dart';
import 'package:keihi/screens/ledger/transactions_page.dart';
import 'package:keihi/screens/ledger/year_summary_page.dart';
import 'package:keihi/screens/profile/budgets_page.dart';
import 'package:keihi/screens/profile/learned_stores_page.dart';
import 'package:keihi/screens/scan/review_page.dart';
import 'package:keihi/main.dart';
import 'package:keihi/screens/testing/quick_feedback_page.dart';
import 'package:keihi/screens/testing/testing_widgets.dart';
import 'package:keihi/screens/testing/usability_test_page.dart';
import 'package:keihi/services/app_lock.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/services/insights.dart';
import 'package:keihi/services/ocr_service.dart';
import 'package:keihi/services/receipt_fallback.dart';
import 'package:keihi/services/relief_summary.dart';
import 'package:keihi/services/reminders.dart';
import 'package:keihi/services/repo.dart';
import 'package:keihi/services/share_intake.dart';
import 'package:keihi/services/user_testing.dart';
import 'package:keihi/widgets/cold_start_intro.dart';
import 'package:keihi/widgets/count_up.dart';
import 'package:keihi/widgets/dialogs.dart';
import 'package:keihi/widgets/transaction_tile.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const _mart = 'receipt_mart.png', _cafe = 'receipt_cafe.png', _notReceipt = 'not_receipt.png';

/// Saves a test transaction straight to Firestore (setup for a case that is about something else).
String _addTxn(String store, double amount, {String category = 'Food', List<TxnItem> items = const []}) =>
    Repo.add(Txn(store: store, amount: amount, date: today, category: category, source: 'manual', items: items));

/// The fingerprint prompt (the real one is a system dialog the test can't touch), answering in turn from [answers]:
/// null = the user cancelled it, true = recognised. [asked] counts the prompts.
class _ScriptedAuth implements LockAuth {
  final List<bool?> answers;
  int asked = 0;
  _ScriptedAuth(this.answers);
  @override
  Future<bool> hasBiometrics() async => true;
  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    final a = answers.isEmpty ? true : answers.removeAt(0);
    if (a == null) throw const LockAuthException(LockAuthError.cancelled);
    return a;
  }
}

void main() {
  initBinding();
  setUpAll(() async {
    await startOnce();
    if (accountReady) await rememberProfile();
  });
  tearDownAll(() async {
    if (!accountReady) return;
    await signInTestAccount();
    await restoreProfile();
    await cleanUp();
  });

  group('functional', () {
    functional('F01', 'Register and log in', (t, notes) async {
      await FirebaseAuth.instance.signOut();
      await launch(t, signedIn: false);
      await waitFor(t, find.byType(LoginScreen));
      await typeInto(t, 'Email', testEmail);
      await typeInto(t, 'Password', testPassword);
      await tapOn(t, find.text('Log in'));
      final i = await waitForAny(t, [find.byType(HomeShell), find.textContaining('Wrong email or password')],
          timeout: const Duration(seconds: 30));
      if (i == 1) {
        // No account yet: register it, as a new user would.
        await tapOn(t, find.text('No account? Register'));
        await typeInto(t, 'Name', 'Keihi Test');
        await typeInto(t, 'Email', testEmail);
        await typeInto(t, 'Password', testPassword);
        await tapOn(t, find.text('Register'));
        await waitFor(t, find.byType(HomeShell), timeout: const Duration(seconds: 30));
        notes.add('registered the test account');
        await prepareProfile();
      } else {
        notes.add('the test account already exists, so it logged in (Register is the same form)');
      }
      await waitFor(t, navTab('Ledger'));
    });

    functional('F02', 'Wrong password', (t, notes) async {
      await FirebaseAuth.instance.signOut();
      await launch(t, signedIn: false);
      await typeInto(t, 'Email', testEmail);
      await typeInto(t, 'Password', 'not-the-password-${DateTime.now().millisecondsSinceEpoch}');
      await tapOn(t, find.text('Log in'));
      final i = await waitForAny(t, [
        find.text('Wrong email or password. Check them and try again.'),
        find.text('Incorrect password. Try again or reset it.'),
        find.textContaining('Too many attempts'),
      ], timeout: const Duration(seconds: 30));
      if (i == 2) throw TestFailure('Firebase answered "too many attempts" instead of the wrong password error');
      expect(find.byType(HomeShell), findsNothing);
      notes.add('error shown under the password field');
    });

    functional('F03', 'Reset password', (t, notes) async {
      await FirebaseAuth.instance.signOut();
      await launch(t, signedIn: false);
      await typeInto(t, 'Email', testEmail);
      await tapOn(t, find.text('Forgot password?'));
      await tapOn(t, find.text('Send link'));
      await waitFor(t, find.text('Check your email'), timeout: const Duration(seconds: 30));
      notes.add('a real reset email was sent to the test account');
    });

    functional('F04', 'Scan with camera', (t, notes) async {},
        manual: 'needs the real camera and the document scanner; the gallery path (F05) runs the same OCR and AI');

    functional('F05', 'Upload from gallery', (t, notes) async {
      await launch(t);
      await scanFromGallery(t, _mart, notes: notes);
      final store = fieldText(t, 'Store name'), total = fieldText(t, 'Total');
      notes.add('store "$store", total $total');
      expect(store.toUpperCase(), contains('ITEST'));
      expect(double.tryParse(total), closeTo(23.85, 0.001));
      await discardReview(t);
    });

    functional('F06', 'Upload a non-receipt photo', (t, notes) async {
      await launch(t);
      await scanFromGallery(t, _notReceipt, expectReview: false, notes: notes);
      expect(find.text('Invalid image'), findsOneWidget);
      await tapOn(t, find.text('Cancel'));
    });

    functional('F07', 'Edit fields and save', (t, notes) async {
      await launch(t);
      await scanFromGallery(t, _mart, notes: notes);
      await pickCategory(t, 'Entertainment');
      await typeInto(t, 'Note (optional)', 'ITEST edited');
      final dup = await saveReview(t);
      if (dup) notes.add('an earlier copy was saved, kept both');
      final saved = await waitForTxn((x) => x.store.toUpperCase().contains('ITEST MART') && x.note == 'ITEST edited');
      expect(saved.category, 'Entertainment');
      // After a save from a scan the app is back on the Scan tab, so the Ledger is offstage (the second run timed
      // out here). The Ledger lists the five newest receipts by date; the sample's date (20/12) is older than the
      // other test receipts, so the row may only be in See all.
      await openTab(t, 'Ledger');
      final row = find.descendant(of: find.byType(TransactionTile), matching: textLike('ITEST MART'));
      final onLedger = await waitForAny(t, [row], timeout: const Duration(seconds: 5)).then((_) => true).catchError((Object _) => false);
      if (!onLedger) {
        await tapOn(t, find.text('See all'));
        await waitFor(t, find.descendant(of: find.byType(TransactionsPage), matching: find.byType(TransactionTile)));
        await scrollTo(t, row, within: find.byType(TransactionsPage));
      }
      expect(row, findsWidgets);
      notes.add('in the ${onLedger ? 'Ledger' : 'Ledger > See all'} list: ${saved.store}, RM ${saved.amount.toStringAsFixed(2)}');
      if (!onLedger) {
        Navigator.of(appContext(t)).pop();
        await waitGone(t, find.byType(TransactionsPage));
      }
    });

    functional('F08', 'Save the same receipt twice', (t, notes) async {
      await launch(t);
      for (var attempt = 0; attempt < 2; attempt++) {
        await scanFromGallery(t, _mart, notes: notes);
        if (await saveReview(t, duplicate: false)) {
          notes.add('duplicate warning shown');
          await discardReview(t);
          return;
        }
        notes.add('no earlier copy, saved one first');
      }
      throw TestFailure('No duplicate warning on the second save');
    });

    functional('F09', 'Delete and undo', (t, notes) async {
      final id = _addTxn('ITEST UNDO', 3.21);
      await launch(t);
      final row = find.ancestor(of: textLike('ITEST UNDO'), matching: find.byType(TransactionTile));
      await waitFor(t, row);
      await t.ensureVisible(row.first);
      await t.drag(row.first, const Offset(-600, 0));
      await waitFor(t, find.text('Undo'));
      // Undo is offered for a few seconds only, so the removal is checked briefly before tapping it.
      await waitForNoTxn((x) => x.id == id, timeout: const Duration(seconds: 2));
      notes.add('removed');
      await t.tap(find.text('Undo'));
      await waitForTxn((x) => x.id == id);
      await waitFor(t, textLike('ITEST UNDO'));
      notes.add('restored by Undo');
    });

    functional('F10', 'Save in airplane mode', (t, notes) async {
      await launch(t);
      await FirebaseFirestore.instance.disableNetwork();
      notes.add('Firestore network off (as in airplane mode)');
      await openManualEntry(t, store: 'ITEST OFFLINE', amount: '5.55');
      await saveReview(t);
      await waitFor(t, textLike('ITEST OFFLINE'));
      await waitForTxn((x) => x.store == 'ITEST OFFLINE');
      notes.add('saved locally and shown in the ledger');
      await FirebaseFirestore.instance.enableNetwork();
      await FirebaseFirestore.instance.waitForPendingWrites().timeout(const Duration(seconds: 60));
      notes.add('synced when back online');
    });

    functional('F11', 'Gemini unavailable', (t, notes) async {
      // Gemini can't be switched off from inside the app, so this runs the fallback on ML Kit's real OCR text of
      // the same receipt: what the scan does when every model fails.
      final ocr = await OcrService().read(File(await fixture(_mart)));
      final p = fallbackParse(ocr.text, aiBusy: true);
      notes.add('fallback store "${p.store}", total ${p.total}');
      expect(p.store, isNotEmpty);
      expect(p.total, closeTo(23.85, 0.001));
    }, network: false, account: false);

    functional('F12', 'Dashboard totals', (t, notes) async {
      _addTxn('ITEST TOTAL A', 10.10);
      _addTxn('ITEST TOTAL B', 20.20);
      await launch(t);
      final now = DateTime.now();
      final end = DateTime.now().add(const Duration(seconds: 20));
      double? shown, sum;
      while (DateTime.now().isBefore(end)) {
        await settle(t, const Duration(milliseconds: 500));
        sum = (await allTxns())
            .where((x) => x.date.year == now.year && x.date.month == now.month)
            .fold<double>(0, (a, x) => a + x.amount);
        final c = find.byType(CountUpMoney);
        shown = c.evaluate().isEmpty ? null : t.widget<CountUpMoney>(c.first).value;
        if (shown != null && (shown - sum).abs() < 0.005) break;
      }
      notes.add('ledger ${shown?.toStringAsFixed(2)}, saved transactions ${sum?.toStringAsFixed(2)}');
      expect(shown, isNotNull);
      expect((shown! - sum!).abs(), lessThan(0.005));
    });

    functional('F13', 'Scan the same store again', (t, notes) async {
      await launch(t);
      await scanFromGallery(t, _mart, notes: notes);
      await pickCategory(t, 'Transport'); // a choice the AI would not make for groceries
      await saveReview(t);
      await waitForTxn((x) => x.store.toUpperCase().contains('ITEST MART') && x.category == 'Transport');
      await scanFromGallery(t, _mart, notes: notes);
      final chip = find.widgetWithText(ChoiceChip, 'Transport');
      await scrollTo(t, chip);
      final remembered = t.widget<ChoiceChip>(chip.first).selected;
      notes.add(remembered ? 'Transport applied from the last scan' : 'category not remembered');
      await discardReview(t);
      expect(remembered, isTrue);
    });

    functional('F14', 'Set a monthly budget', (t, notes) async {
      await launch(t);
      unawaited(openPage<void>(appContext(t), const BudgetsPage()));
      final fields = find.descendant(of: find.byType(BudgetsPage), matching: find.byType(TextField));
      await waitFor(t, fields);
      await t.enterText(fields.first, '500');
      await tapOn(t, find.text('Save budgets'));
      final end = DateTime.now().add(const Duration(seconds: 20));
      while ((await Repo.profile().first)['monthlyBudget'] != 500 && DateTime.now().isBefore(end)) {
        await settle(t, const Duration(milliseconds: 500));
      }
      expect((await Repo.profile().first)['monthlyBudget'], 500);
      if (find.byType(BudgetsPage).evaluate().isNotEmpty) Navigator.of(appContext(t)).pop();
      await waitFor(t, find.textContaining('RM 500.00', findRichText: true));
      notes.add('Ledger shows the budget line with RM 500.00');
    });

    functional('F15', 'Budget alert', (t, notes) async {
      await Repo.saveBudgets(500, {'Food': 1});
      await Repo.saveProfile({'budgetAlertsDismissed': <String, dynamic>{}});
      _addTxn('ITEST ALERT', 5.00);
      await launch(t);
      await waitFor(t, find.text('Food budget used up'), timeout: const Duration(seconds: 30));
      final alerts = budgetAlerts(budgets: {'Food': 1}, spent: {'Food': 5});
      expect(alerts.single.threshold, 100);
      notes.add('"Food budget used up" card on the Ledger');
    });

    functional('F16', 'Tax relief year summary', (t, notes) async {
      _addTxn('ITEST BOOKS', 30, category: 'Shopping', items: const [
        TxnItem(name: 'ITEST BOOK', price: 30, relief: 'Lifestyle', reliefSource: 'manual'),
      ]);
      await launch(t);
      unawaited(openPage<void>(appContext(t), YearSummaryPage(year: DateTime.now().year)));
      await waitFor(t, find.text('Total tagged'));
      await waitFor(t, textLike('Lifestyle'));
      final s = ReliefYearSummary.of(await allTxns(), ReliefRules.current, DateTime.now().year);
      notes.add('tagged ${s.claimed.toStringAsFixed(2)} in ${s.itemCount} items');
      expect(s.claimed, greaterThanOrEqualTo(30));
    });

    functional('F17', 'Tax relief PDF export', (t, notes) async {
      await launch(t);
      unawaited(openPage<void>(appContext(t), YearSummaryPage(year: DateTime.now().year)));
      await waitFor(t, find.text('Export PDF'));
      // The same PDF Export PDF makes; the share sheet it opens next is the phone's own and isn't tapped.
      final s = ReliefYearSummary.of(await allTxns(), ReliefRules.current, DateTime.now().year);
      final pdf = await reliefSummaryPdf(s);
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      notes.add('PDF made, ${(pdf.length / 1024).toStringAsFixed(1)} KB');
    });

    functional('F18', 'Ask Keihi', (t, notes) async {
      await launch(t);
      unawaited(openPage<void>(appContext(t), const AskKeihiPage()));
      await askAndWait(t, 'How much did I spend this month?');
      expect(find.text('Retry'), findsNothing, reason: 'the answer failed');
      notes.add('answered');
    });

    functional('F19', 'Warranty reminder', (t, notes) async {
      await launch(t);
      await openManualEntry(t, store: 'ITEST WARRANTY', amount: '99.00');
      await scrollTo(t, find.widgetWithText(ChoiceChip, '1 year'));
      await t.tap(find.widgetWithText(ChoiceChip, '1 year').first);
      await settle(t, const Duration(milliseconds: 300));
      await saveReview(t);
      final x = await waitForTxn((x) => x.store == 'ITEST WARRANTY');
      expect(x.warrantyUntil, DateTime(today.year + 1, today.month, today.day));
      notes.add('until ${x.warrantyUntil}');
      await settle(t, const Duration(seconds: 2));
      final pending = await FlutterLocalNotificationsPlugin().pendingNotificationRequests();
      final scheduled = pending.any((r) => r.id == warrantyIdOf(x.id!));
      notes.add(scheduled ? 'reminder scheduled' : 'no reminder scheduled (notification permission?)');
      expect(scheduled, isTrue);
    });

    functional('F20', 'Share to Keihi', (t, notes) async {
      await launch(t);
      // What Android's share sheet hands over (MainActivity -> keihi/share), the same path as a real share.
      addShared(SharedBatch([File(await fixture(_cafe))]));
      await waitForReviewOrInvalid(t, notes: notes);
      notes.add('review opened for "${fieldText(t, 'Store name')}"');
      await discardReview(t);
    });

    functional('F21', 'App lock', (t, notes) async {
      var clock = DateTime.now();
      final real = AppLock.instance;
      // The lock screen asks for the fingerprint by itself as soon as it shows. The first prompt is cancelled, so
      // the app must stay locked and offer Unlock; the second (from the Unlock button) is recognised.
      final auth = _ScriptedAuth([null, true]);
      final lock = AppLock(auth: auth, store: DeviceStore.memory(), clock: () => clock);
      AppLock.instance = lock;
      try {
        await lock.setEnabled(true);
        await launch(t);
        lock.wentAway();
        clock = clock.add(AppLock.kLockAfter + const Duration(seconds: 1));
        lock.cameBack();
        await waitFor(t, find.text('Keihi is locked'));
        notes.add('locked after 30 s away');
        await waitFor(t, find.text(lockMessage(LockResult.cancelled)!));
        expect(auth.asked, 1, reason: 'the lock screen asks once by itself');
        expect(lock.locked.value, isTrue, reason: 'a cancelled prompt keeps the app locked');
        notes.add('asked at once; cancelled, so it stayed locked');
        await tapOn(t, find.text('Unlock'));
        await waitGone(t, find.text('Keihi is locked'));
        expect(auth.asked, 2);
        expect(lock.locked.value, isFalse);
        notes.add('Unlock asked again and opened the app');
      } finally {
        AppLock.instance = real;
      }
    }, network: true);

    functional('F22', 'Receipt in another currency', (t, notes) async {
      await launch(t);
      await openManualEntry(t, store: 'ITEST TOKYO', amount: '');
      await tapOn(t, find.text('Paid in another currency?'));
      await tapOn(t, find.text('Japanese yen'));
      await typeInto(t, 'Amount on the receipt', '610');
      await typeInto(t, 'Rate: 1 JPY in RM', '0.025806');
      await saveReview(t);
      final x = await waitForTxn((x) => x.store == 'ITEST TOKYO');
      notes.add('${x.currency} ${x.originalAmount} at ${x.fxRate} = RM ${x.amount.toStringAsFixed(2)}');
      expect(x.currency, 'JPY');
      expect(x.originalAmount, 610);
      expect(x.amount, closeTo(15.74, 0.001));
    });

    functional('F23', 'Currency converter', (t, notes) async {
      await launch(t);
      unawaited(openPage<void>(appContext(t), const ConverterPage()));
      final input = find.descendant(of: find.byType(ConverterPage), matching: find.byType(TextField));
      await waitFor(t, input);
      await t.enterText(input.first, '100');
      final copy = find.ancestor(of: find.text('Copy result'), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
      final end = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(end) && t.widget<ButtonStyleButton>(copy.first).onPressed == null) {
        await settle(t, const Duration(milliseconds: 300));
      }
      expect(t.widget<ButtonStyleButton>(copy.first).onPressed, isNotNull, reason: 'no rate arrived');
      notes.add('100 converted with a fetched rate');
    });

    functional('F24', 'Teach Keihi (learned stores)', (t, notes) async {
      await Repo.remember(Txn(store: 'ITEST LEARN', amount: 1, date: today, category: 'Food'), detected: 'ITEST LEARN');
      await launch(t);
      unawaited(openPage<void>(appContext(t), const LearnedStoresPage()));
      await waitFor(t, find.text('Learned stores'));
      await typeInto(t, 'Search stores', 'itest learn');
      await waitFor(t, textLike('ITEST LEARN'));
      notes.add('the learned store is listed');
    });

    functional('F25', 'Offline ledger', (t, notes) async {
      _addTxn('ITEST CACHED', 7.77);
      await FirebaseFirestore.instance.waitForPendingWrites().timeout(const Duration(seconds: 30));
      await launch(t);
      await waitFor(t, textLike('ITEST CACHED'));
      await FirebaseFirestore.instance.disableNetwork();
      await t.pumpWidget(const SizedBox());
      await launch(t); // the app opened again with no network
      await waitFor(t, textLike('ITEST CACHED'));
      notes.add('the ledger opened from the phone cache with the network off');
    });

    functional('F26', 'Share feedback', (t, notes) async {
      sentFeedback.clear();
      await launch(t);
      unawaited(openPage<Object?>(appContext(t), const QuickFeedbackPage())); // Settings > Help improve Keihi > Share feedback
      await waitFor(t, find.byType(QuickFeedbackPage));
      final semantics = t.ensureSemantics();
      try {
        await tapOn(t, find.bySemanticsLabel('Good'));
      } finally {
        semantics.dispose();
      }
      await tapOn(t, find.text(UtText.send));
      await waitFor(t, find.text(UtText.thanksTitle));
      expect(sentFeedback.last['type'], 'quick');
      notes.add('sent to the test list, not the research collection');
    }, network: false);

    functional('F27', 'Short test: Next person', (t, notes) async {
      sentFeedback.clear();
      await launch(t);
      await UserTesting.instance.startTest();
      final tasks = {for (var n = 1; n <= 5; n++) n: TaskResult(n, TaskOutcome.done, stuck: 0, ease: 4, timeMs: 1000 * n)};
      unawaited(openPage<String>(appContext(t), QuestionnairePage(tasks: tasks, includePssuq: false)));
      for (var i = 0; i < UtText.psm1.length + UtText.sus.length; i++) {
        await tapOn(t, find.text('Agree'));
        await settle(t, const Duration(milliseconds: 1200)); // the next statement slides in
      }
      for (var i = 0; i < 3; i++) {
        await tapOn(t, find.widgetWithText(BigChoice, UtText.skip));
        await settle(t, const Duration(milliseconds: 1200));
      }
      await waitFor(t, find.text(UtText.thanksTitle));
      await scrollTo(t, find.text(UtText.nextPerson), within: find.byType(QuestionnairePage));
      await tapOn(t, find.text(UtText.nextPerson));
      await waitGone(t, find.byType(QuestionnairePage));
      expect(sentFeedback.last['type'], 'usability');
      expect(await UserTesting.instance.consentDate(), isNull, reason: 'the next person starts fresh');
      notes.add('response sent to the test list; the tester was cleared');
    }, network: false);

    functional('F28', 'Dark mode', (t, notes) async {
      await Repo.saveProfile({'themeMode': 'dark'});
      await launch(t);
      final end = DateTime.now().add(const Duration(seconds: 15));
      while (Theme.of(appContext(t)).brightness != Brightness.dark && DateTime.now().isBefore(end)) {
        await settle(t, const Duration(milliseconds: 300));
      }
      expect(Theme.of(appContext(t)).brightness, Brightness.dark);
      await openTab(t, 'Profile');
      await openTab(t, 'Ledger');
      notes.add('the app is dark; theme put back afterwards');
    });

    functional('F29', 'Monthly insights', (t, notes) async {
      _addTxn('ITEST INSIGHT', 12.30);
      final m = DateTime(DateTime.now().year, DateTime.now().month);
      final insight = await loadInsight(await allTxns(), m,
          read: () => Repo.readInsight(monthKey(m)), write: (d) => Repo.writeInsight(monthKey(m), d));
      notes.add(insight.hasText ? insight.sentences.first : 'the AI did not answer; the numbers only');
      expect(insight.hasText, isTrue);
    });

    functional('F30', 'Delete account', (t, notes) async {},
        manual: 'deletes the account and all its data, so it is never run automatically; test by hand on a spare account');
  });

  group('performance', () {
    /// After a failed try: the app started again on the Ledger.
    Future<void> Function() restart(WidgetTester t) => () async {
          await t.pumpWidget(const SizedBox());
          await launch(t);
        };

    performance('P1', 'scan to review', (t) async {
      await launch(t);
      await openTab(t, 'Scan');
      await timed('scan to review', () async {
        await tapOn(t, find.text('Choose from gallery'));
        await waitForReviewOrInvalid(t);
      },
          prepare: () async => pickerQueue.add(await fixture(_cafe)),
          after: () => discardReview(t),
          recover: () async {
            await restart(t)();
            await openTab(t, 'Scan');
          },
          note: 'tap Choose from gallery (sample photo returned at once) to the review screen: OCR, photo check, Gemini');
    });

    performance('P2', 'save a receipt', (t) async {
      await launch(t);
      // Only the save itself: the clock starts at the tap on Save and stops at the first Repo.txns() event that
      // holds the new receipt (Firestore's local cache, before the server sync), checked every 16 ms. The coin,
      // the page pop and the Ledger row come after, untimed (the second run's 9.6 s average mostly was saveReview's
      // up-to-8 s wait for a duplicate question that never came).
      var n = 0;
      var store = '';
      Completer<void>? saved;
      StreamSubscription<List<Txn>>? sub;
      await timed('save a receipt', () async {
        await t.tap(find.text('Save').first, warnIfMissed: false);
        final end = DateTime.now().add(const Duration(seconds: 20));
        while (!saved!.isCompleted) {
          if (DateTime.now().isAfter(end)) throw TestFailure('$store not in Repo.txns() 20 s after Save');
          if (find.text('Possible duplicate').evaluate().isNotEmpty) throw TestFailure('asked Possible duplicate for $store');
          await t.pump(const Duration(milliseconds: 16));
        }
      }, prepare: () async {
        store = 'ITEST PERF ${++n}';
        await openManualEntry(t, store: store, amount: '1.0$n');
        FocusManager.instance.primaryFocus?.unfocus(); // the keyboard closes, as when the user taps Save
        await t.ensureVisible(find.text('Save').first);
        await settle(t, const Duration(milliseconds: 400));
        final first = Completer<void>(), done = Completer<void>();
        saved = done;
        await sub?.cancel();
        sub = Repo.txns().listen((list) {
          if (!first.isCompleted) first.complete();
          if (!done.isCompleted && list.any((x) => x.store == store)) done.complete();
        });
        await first.future.timeout(const Duration(seconds: 15)); // listening before the clock starts
        if (done.isCompleted) throw TestFailure('$store was already saved');
      }, after: () async {
        await sub?.cancel();
        sub = null;
        await waitGone(t, find.byType(ReviewPage));
        await settle(t);
        await waitFor(t, textLike(store)); // the row shows in the Ledger (checked, not timed)
      }, recover: () async {
        await sub?.cancel();
        sub = null;
        await restart(t)();
      },
          note: 'tap Save on a filled Add expense form to the new receipt in Firestore\'s local cache '
              '(first Repo.txns() event holding it, polled every 16 ms); excludes the coin, page-pop and Ledger '
              'animations; the Ledger row is then checked untimed');
    });

    performance('P3', 'open the ledger', (t) async {
      await launch(t);
      await timed('open the ledger', () async {
        await tapOn(t, find.text('See all'));
        await waitFor(t, find.descendant(of: find.byType(TransactionsPage), matching: find.byType(TransactionTile)));
      }, after: () async {
        Navigator.of(appContext(t)).pop();
        await waitGone(t, find.byType(TransactionsPage));
      }, recover: restart(t), note: 'tap See all to the first row of the full transaction list');
    });

    performance('P4', 'app start (warm, in-process)', (t) async {
      await signInTestAccount();
      await timed('app start (warm, in-process)', () => launchTimed(t),
          prepare: () async {
            await t.pumpWidget(const SizedBox());
            await settle(t, const Duration(milliseconds: 500));
          },
          note: 'NOT a cold start: inside the running test process (Flutter engine and Firebase already started), '
              'from building the app to the Ledger with its month total. For process start, see app start (cold) '
              '(run_tests.ps1 -ColdStart)');
    });

    performance('P5', 'Ask Keihi answer', (t) async {
      await launch(t);
      await timed('Ask Keihi answer', () => askAndWait(t, 'What was my biggest receipt this month?'),
          prepare: () async {
            unawaited(openPage<void>(appContext(t), const AskKeihiPage()));
            await waitFor(t, find.text('Ask about your receipts'));
          },
          after: () async {
            // A failed answer (Retry shown) is a failed try, not a timing.
            if (find.text('Retry').evaluate().isNotEmpty) throw TestFailure('the answer failed (Retry shown)');
            Navigator.of(appContext(t)).pop();
            await waitGone(t, find.byType(AskKeihiPage));
          },
          recover: restart(t),
          note: 'tap Send to the answer (Gemini)');
    });
  });
}

/// Types [question] in Ask Keihi, sends it and waits for the answer (up to 60 s).
Future<void> askAndWait(WidgetTester t, String question) async {
  await waitFor(t, find.text('Ask about your receipts'));
  await t.enterText(find.ancestor(of: find.text('Ask about your receipts'), matching: find.byType(TextField)).first, question);
  await t.pump();
  await t.tap(find.byTooltip('Send'));
  await t.pump(const Duration(milliseconds: 100));
  await waitGone(t, find.text('Looking at your receipts...'), timeout: const Duration(seconds: 60));
  await waitFor(t, find.text(question));
  await settle(t, const Duration(milliseconds: 300));
}

/// From an empty screen to the Ledger with its month total, as at a start (the engine and Firebase already run).
/// The cold-start intro is reset first, so it plays as on a real start.
Future<void> launchTimed(WidgetTester t) async {
  ColdStartIntro.reset();
  await t.pumpWidget(const KeihiApp());
  await waitFor(t, find.byType(HomeShell), timeout: const Duration(seconds: 30));
  await waitFor(t, find.byType(CountUpMoney), timeout: const Duration(seconds: 30));
}
