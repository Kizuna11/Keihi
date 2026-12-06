// Tests for countFeedback: thumbs up / down per AI source (counts only).
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/ai_feedback.dart';

Txn _t(String feedback, String source) => Txn(
    store: 'S', amount: 1, date: DateTime(2026, 12, 6), category: 'Food', aiFeedback: feedback, aiSource: source);

void main() {
  test('counts good and bad per source', () {
    final counts = countFeedback([
      _t('good', 'gemini-a'),
      _t('good', 'gemini-a'),
      _t('bad', 'gemini-a'),
      _t('bad', 'gemini-b'),
    ]);
    expect(counts['gemini-a'], const FeedbackCount(good: 2, bad: 1));
    expect(counts['gemini-b'], const FeedbackCount(good: 0, bad: 1));
  });

  test('transactions without feedback are not counted', () {
    expect(countFeedback([_t('', 'gemini-a'), _t('', 'fallback')]), isEmpty);
    expect(countFeedback(const []), isEmpty);
  });

  test('fallback is its own source', () {
    expect(countFeedback([_t('bad', 'fallback')]).keys, ['fallback']);
  });

  test('feedback without a source is counted as unknown', () {
    expect(countFeedback([_t('good', '')])['unknown'], const FeedbackCount(good: 1));
  });

  test('sources come out sorted by name', () {
    final counts = countFeedback([_t('good', 'zeta'), _t('good', 'alpha'), _t('bad', 'mid')]);
    expect(counts.keys, ['alpha', 'mid', 'zeta']);
  });

  test('an unexpected feedback value is ignored', () {
    expect(countFeedback([_t('meh', 'gemini-a')]), isEmpty);
  });
}
