// Tests for "Save and check later": when it is offered (offerCheckLater) and the needs-review list filter.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/review_flags.dart';
import 'package:keihi/services/txn_filters.dart';

bool _offer({bool isNewScan = true, bool hasWarnings = false, bool fromFallback = false, bool usedPhotoAnyway = false}) =>
    offerCheckLater(
        isNewScan: isNewScan, hasWarnings: hasWarnings, fromFallback: fromFallback, usedPhotoAnyway: usedPhotoAnyway);

Txn _txn(String store, {bool needsReview = false}) =>
    Txn(store: store, amount: 10, date: DateTime(2026, 12, 6), category: 'Food', needsReview: needsReview);

void main() {
  group('offerCheckLater', () {
    test('a clean AI scan only gets Save', () => expect(_offer(), isFalse));
    test('number warnings offer check later', () => expect(_offer(hasWarnings: true), isTrue));
    test('a fallback result offers check later', () => expect(_offer(fromFallback: true), isTrue));
    test('"Use anyway" on the photo check offers check later', () => expect(_offer(usedPhotoAnyway: true), isTrue));
    test('all three together still offer it once', () {
      expect(_offer(hasWarnings: true, fromFallback: true, usedPhotoAnyway: true), isTrue);
    });
    test('manual entries and edits never offer it, even with warnings', () {
      expect(_offer(isNewScan: false, hasWarnings: true, fromFallback: true, usedPhotoAnyway: true), isFalse);
    });
  });

  group('needingReview', () {
    test('keeps only flagged transactions, in order', () {
      final list = [_txn('A', needsReview: true), _txn('B'), _txn('C', needsReview: true)];
      expect(needingReview(list).map((t) => t.store), ['A', 'C']);
    });
    test('an empty list or none flagged gives nothing', () {
      expect(needingReview(const []), isEmpty);
      expect(needingReview([_txn('A'), _txn('B')]), isEmpty);
    });
  });
}
