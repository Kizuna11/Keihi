// The review screen's linked numbers for another currency: RM from the original and the rate, the rate from a typed RM amount, fetched rates never replacing a typed one, and the last typed rate when offline.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/currency.dart';
import 'package:keihi/screens/scan/foreign_amounts.dart';
import 'package:keihi/services/fx_service.dart';

void main() {
  late TextEditingController original, rate, rm;
  late ForeignAmounts fx;
  setUp(() {
    original = TextEditingController(text: '12');
    rate = TextEditingController();
    rm = TextEditingController();
    fx = ForeignAmounts(original: original, rate: rate, ringgit: rm);
  });

  test('a fetched rate fills the rate, its source and date, and the RM total', () {
    expect(fx.rateByHand, isFalse);
    expect(fx.applyFetched(FxRate(4.42, DateTime(2026, 12, 7), FxService.bnm)), isTrue);
    expect(rate.text, '4.42');
    expect(rm.text, '53.04');
    expect(fx.source, 'BNM');
    expect(fx.rateDate, DateTime(2026, 12, 7));
    expect((fx.ringgitValue, fx.rateToSave), (53.04, 4.42));
  });

  test('editing the original or the rate updates the RM total', () {
    fx.applyFetched(FxRate(4.42, DateTime(2026, 12, 7), FxService.bnm));
    original.text = '20';
    fx.originalChanged();
    expect(rm.text, '88.40');
    expect(fx.source, 'BNM', reason: 'the rate is still the fetched one');
    rate.text = '4.5';
    fx.rateChanged();
    expect(rm.text, '90.00');
    expect(fx.source, FxService.typed);
    expect(fx.rateDate, isNull);
  });

  test('typing the RM total works out the rate (RM / original) and keeps the RM amount exactly', () {
    fx.applyFetched(FxRate(4.42, DateTime(2026, 12, 7), FxService.bnm));
    rm.text = '54.10'; // what the card actually charged
    fx.ringgitChanged();
    expect(fx.ringgitValue, 54.10);
    expect(fx.rateToSave, closeTo(54.10 / 12, 1e-12));
    expect(rate.text, formatRate(54.10 / 12));
    expect(fx.source, FxService.typed);
    expect(toRinggit(12, fx.rateToSave!), 54.10);
    // Then editing the original goes back to original x rate.
    original.text = '10';
    fx.originalChanged();
    expect(fx.ringgitTyped, isFalse);
    expect(fx.ringgitValue, toRinggit(10, double.parse(rate.text)));
  });

  test('a rate set by hand is never replaced by a fetched one (a new date keeps it)', () {
    rate.text = '4.6';
    fx.rateChanged();
    expect(fx.applyFetched(FxRate(4.42, DateTime(2026, 12, 7), FxService.bnm)), isFalse);
    expect(rate.text, '4.6');
    final saved = ForeignAmounts(
        original: TextEditingController(text: '12'),
        rate: TextEditingController(text: '4.45'),
        ringgit: TextEditingController(text: '53.40'));
    expect(saved.rateByHand, isTrue, reason: 'an older saved rate without a source counts as set by hand');
    final fetched = ForeignAmounts(
        original: TextEditingController(text: '12'),
        rate: TextEditingController(text: '4.42'),
        ringgit: TextEditingController(text: '53.04'),
        source: FxService.bnm,
        rateDate: DateTime(2026, 11, 3));
    expect(fetched.rateByHand, isFalse, reason: 'a fetched rate follows a new date');
  });

  test('offline: the last typed rate fills an empty field only; another currency starts over', () {
    fx.fillLastTyped(4.4);
    expect(rate.text, '4.40');
    expect(rm.text, '52.80');
    expect(fx.source, FxService.typed);
    fx.fillLastTyped(9);
    expect(rate.text, '4.40', reason: 'not over a rate already there');
    fx.reset();
    expect((rate.text, fx.source, fx.rateDate, fx.rateByHand), ('', '', null, false));
  });

  test('a saved receipt keeps its RM amount and exact rate until the amount or rate is edited', () {
    final rate0 = 54.10 / 12;
    final saved = ForeignAmounts(
        original: TextEditingController(text: '12'),
        rate: TextEditingController(text: formatRate(rate0)),
        ringgit: TextEditingController(text: '54.10'),
        source: FxService.typed,
        savedRate: rate0);
    expect(saved.ringgitValue, 54.10);
    expect(saved.rateToSave, rate0, reason: 'not the rounded one on screen');
    saved.original.text = '10';
    saved.originalChanged();
    expect(saved.ringgitValue, toRinggit(10, rate0));
  });

  test('no amount or no rate: nothing to save yet', () {
    expect(fx.ringgitValue, isNull);
    expect(fx.rateToSave, isNull);
    rm.text = '50';
    original.clear();
    fx.ringgitChanged();
    expect(fx.ringgitTyped, isFalse, reason: 'no original amount to divide by');
  });
}
