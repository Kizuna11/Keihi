// An RM amount in tabular figures (digits keep their width, so a count-up doesn't jump) and a heavier weight than labels.
import 'package:flutter/material.dart';
import '../utils/format.dart';

/// [value] as money (formatMoney), in [style] with tabular figures and at least [weight]. A style that is already
/// heavier (the big totals, w800) keeps its weight.
class AmountText extends StatelessWidget {
  final double value;
  final TextStyle? style;
  final FontWeight weight;
  final TextAlign? textAlign;
  const AmountText(this.value, {super.key, this.style, this.weight = defaultWeight, this.textAlign});

  /// Amounts are bolder than the labels next to them (labels are w500 to w600).
  static const defaultWeight = FontWeight.w700;

  /// [base] for an amount: tabular figures, and [weight] unless [base] is heavier. Also used where an amount is drawn
  /// without this widget (the count-up).
  static TextStyle styleOf(TextStyle? base, {FontWeight weight = defaultWeight}) {
    final b = base ?? const TextStyle();
    final w = b.fontWeight != null && b.fontWeight!.value > weight.value ? b.fontWeight! : weight;
    return b.copyWith(fontWeight: w, fontFeatures: const [FontFeature.tabularFigures()]);
  }

  @override
  Widget build(BuildContext context) =>
      Text(formatMoney(value), style: styleOf(style ?? DefaultTextStyle.of(context).style, weight: weight), textAlign: textAlign);
}
