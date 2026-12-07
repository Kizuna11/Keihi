// The three linked numbers of a receipt in another currency (the amount on the receipt, the rate and the RM total) and where the rate came from; editing any one updates the others.
import 'package:flutter/widgets.dart';
import '../../models/currency.dart';
import '../../services/fx_service.dart';
import '../../utils/format.dart';

class ForeignAmounts {
  final TextEditingController original, rate, ringgit;

  /// [FxService.bnm], [FxService.blended], [FxService.typed], or '' for a rate saved before rates were fetched.
  String source;

  /// The day a fetched rate applies to; null for a typed one.
  DateTime? rateDate;

  /// True while the RM total is kept as it is (typed directly, or as saved): the rate follows it.
  bool ringgitTyped;

  /// The rate unrounded (fetched, saved, or RM / original), while the field still shows it rounded.
  double? _exact;

  /// [savedRate]: a saved receipt's rate; its RM total is then kept as saved until the amount or rate is edited.
  ForeignAmounts(
      {required this.original, required this.rate, required this.ringgit, this.source = '', this.rateDate, double? savedRate})
      : ringgitTyped = savedRate != null,
        _exact = savedRate;

  static double? _n(TextEditingController c) => double.tryParse(c.text.trim());
  double? get originalValue => _n(original);
  double? get rateValue {
    if (_exact case final e? when formatRate(e) == rate.text.trim()) return e;
    final r = _n(rate);
    return r == null || r <= 0 ? null : r;
  }

  /// Set by hand (typed, or an older saved rate): a new date or a fetched rate does not replace it.
  bool get rateByHand => source == FxService.typed || (source.isEmpty && rateValue != null);

  /// The RM amount to save: as typed, or the original at the rate.
  double? get ringgitValue {
    if (ringgitTyped) {
      final rm = _n(ringgit);
      return rm == null || rm <= 0 ? null : rm;
    }
    final o = originalValue, r = rateValue;
    return o == null || r == null ? null : toRinggit(o, r);
  }

  /// The rate to save, unrounded: RM / original after the RM total was typed, so it gives back that RM amount.
  double? get rateToSave => rateValue;

  void _fillRinggit() {
    if (ringgitValue case final rm?) ringgit.text = formatAmountInput(rm);
  }

  void originalChanged() {
    ringgitTyped = false;
    _fillRinggit();
  }

  void rateChanged() {
    _exact = null;
    source = FxService.typed;
    rateDate = null;
    ringgitTyped = false;
    _fillRinggit();
  }

  /// The RM total typed directly: the rate becomes RM / original.
  void ringgitChanged() {
    final rm = _n(ringgit), o = originalValue;
    final r = rm == null || o == null ? null : rateFrom(rm, o);
    if (r == null) return;
    _exact = r;
    rate.text = formatRate(r);
    source = FxService.typed;
    rateDate = null;
    ringgitTyped = true;
  }

  /// A rate from the rate service, unless one was set by hand in the meantime.
  bool applyFetched(FxRate r) {
    if (rateByHand) return false;
    _exact = r.rate;
    rate.text = formatRate(r.rate);
    source = r.source;
    rateDate = r.date;
    ringgitTyped = false;
    _fillRinggit();
    return true;
  }

  /// A rate typed earlier for this currency on this phone, when none could be fetched and the field is empty.
  void fillLastTyped(double last) {
    if (rate.text.trim().isNotEmpty) return;
    _exact = last;
    rate.text = formatRate(last);
    source = FxService.typed;
    rateDate = null;
    ringgitTyped = false;
    _fillRinggit();
  }

  /// Another currency picked: forget the old rate (a new one is fetched).
  void reset() {
    _exact = null;
    rate.clear();
    source = '';
    rateDate = null;
    ringgitTyped = false;
  }
}
