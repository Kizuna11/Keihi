// Money that counts up to its value when it first shows, and from the old to the new value when it changes.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'amount_text.dart';

/// Shows [value] as money, counting up to it. Screen readers always hear the final amount, and with
/// "reduce animations" on the final amount shows at once.
class CountUpMoney extends StatelessWidget {
  final double value;
  final TextStyle? style;
  static const duration = Duration(milliseconds: 600);
  const CountUpMoney(this.value, {super.key, this.style});

  @override
  Widget build(BuildContext context) => Semantics(
        label: formatMoney(value),
        child: ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration,
            curve: Motion.curve,
            builder: (_, v, _) => Text(formatMoney(v), style: AmountText.styleOf(style)),
          ),
        ),
      );
}
