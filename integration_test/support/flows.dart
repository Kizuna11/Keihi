// Common steps through the real app for the integration tests: scan from the gallery, review, manual entry and save.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/review_page.dart';
import 'package:keihi/widgets/dialogs.dart';
import 'harness.dart';

/// Scan tab > Choose from gallery with [fixtureName], through to the review screen (or the Invalid image sheet when
/// [expectReview] is false). Says yes to "Use anyway" when the quality check asks.
Future<void> scanFromGallery(WidgetTester t, String fixtureName, {bool expectReview = true, Notes? notes}) async {
  await openTab(t, 'Scan');
  pickerQueue.add(await fixture(fixtureName));
  await tapOn(t, find.text('Choose from gallery'));
  await waitForReviewOrInvalid(t, expectReview: expectReview, notes: notes);
}

/// After a photo was handed over: waits for OCR and Gemini (up to 90 s) and the review screen.
Future<void> waitForReviewOrInvalid(WidgetTester t, {bool expectReview = true, Notes? notes}) async {
  final review = find.byType(ReviewPage), useAnyway = find.text('Use anyway'), invalid = find.text('Invalid image');
  var i = await waitForAny(t, [review, useAnyway, invalid], timeout: const Duration(seconds: 90));
  if (i == 1) {
    notes?.add('quality check asked, used anyway');
    await tapOn(t, useAnyway);
    i = await waitForAny(t, [review, invalid], timeout: const Duration(seconds: 90)) == 0 ? 0 : 2;
  }
  if (expectReview && i != 0) throw TestFailure('Expected the review screen, got Invalid image');
  if (!expectReview && i == 0) throw TestFailure('Expected Invalid image, got the review screen');
  await settle(t);
}

/// The TextField labelled [label] on the screen now, and its text.
TextField field(WidgetTester t, String label) =>
    t.widget<TextField>(find.ancestor(of: find.text(label), matching: find.byType(TextField)).first);

String fieldText(WidgetTester t, String label) => field(t, label).controller?.text ?? '';

/// Opens Add expense (the same form the Ledger's Add expense tile opens) and fills the store and amount.
Future<void> openManualEntry(WidgetTester t, {required String store, required String amount}) async {
  unawaited(openPage<void>(appContext(t), const ReviewPage.manual()));
  await waitFor(t, find.byType(ReviewPage));
  await settle(t);
  await typeInto(t, 'Store or item name', store);
  await typeInto(t, 'Total', amount);
}

/// Taps Save on the review screen. A "Possible duplicate" question is answered with [duplicate] (true = Save
/// anyway, false = Cancel); returns whether it was asked. Waits until the review screen has closed when saved.
Future<bool> saveReview(WidgetTester t, {bool duplicate = true}) async {
  FocusManager.instance.primaryFocus?.unfocus(); // the keyboard closes, as when the user taps Save
  await tapOn(t, find.text('Save'));
  final asked = await waitForAny(t, [find.text('Possible duplicate'), find.byType(ReviewPage).hitTestable()],
          timeout: const Duration(seconds: 8))
      .then((i) => i == 0)
      .catchError((Object _) => false);
  if (asked) {
    if (duplicate) {
      await tapOn(t, find.descendant(of: find.byType(BottomSheet), matching: find.text('Save')));
    } else {
      await tapOn(t, find.text('Cancel'));
      return true;
    }
  }
  await waitGone(t, find.byType(ReviewPage));
  await settle(t);
  return asked;
}

/// Discard on the review screen.
Future<void> discardReview(WidgetTester t) async {
  await tapOn(t, find.text('Discard'));
  await waitGone(t, find.byType(ReviewPage));
  await settle(t);
}

/// Taps a category chip on the review screen (scrolling to it).
Future<void> pickCategory(WidgetTester t, String category) async {
  final chip = find.widgetWithText(ChoiceChip, category);
  await scrollTo(t, chip);
  await t.tap(chip.first);
  await settle(t, const Duration(milliseconds: 300));
}

/// Polls Firestore (cache first) until a transaction matches [test]; returns it.
Future<Txn> waitForTxn(bool Function(Txn) test, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    for (final x in await allTxns()) {
      if (test(x)) return x;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw TestFailure('No saved transaction matched within ${timeout.inSeconds} s');
}

/// Polls until no transaction matches [test].
Future<void> waitForNoTxn(bool Function(Txn) test, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (!(await allTxns()).any(test)) return;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw TestFailure('A transaction still matched after ${timeout.inSeconds} s');
}

DateTime get today {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}
