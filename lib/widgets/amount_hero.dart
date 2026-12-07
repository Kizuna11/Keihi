// The amount flies from a transaction's row into the large Total field when its details open, and back on return.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'amount_text.dart';

/// Wraps the amount in a list row and the Total field of the same saved transaction ([id]). During the page
/// change a plain amount moves and grows between the two (the field itself appears when it lands). No hero for
/// unsaved receipts, or when animations are reduced.
class AmountHero extends StatelessWidget {
  final String? id;
  final double amount;
  final Widget child;
  const AmountHero({super.key, required this.id, required this.amount, required this.child});

  @override
  Widget build(BuildContext context) {
    final txnId = id;
    if (txnId == null || MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(
      tag: 'txn-amount-$txnId',
      flightShuttleBuilder: (flight, animation, direction, from, to) {
        final tt = Theme.of(flight).textTheme;
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) => Material(
            type: MaterialType.transparency,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(formatMoney(amount),
                    style: AmountText.styleOf(
                            TextStyle.lerp(tt.titleSmall, tt.displaySmall, Motion.curve.transform(animation.value)))
                        .copyWith(color: Theme.of(flight).colorScheme.onSurface)),
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
}
