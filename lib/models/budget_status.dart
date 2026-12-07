// How far through a budget the spending is (on track, getting close, almost at the limit, over), and its status colour.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Thresholds for the budget ring and the category budget bars. Display only: the budget maths is unchanged.
enum BudgetStatus {
  onTrack('On track'), // below 60% used
  close('Getting close'), // 60% to 85%
  nearLimit('Almost at limit'), // above 85%, not over yet
  over('Over budget'); // more spent than the budget

  final String label;
  const BudgetStatus(this.label);

  static const closeFrom = 0.60, nearFrom = 0.85;

  /// The status for [spent] of [budget]. No budget (0 or less) is always on track.
  static BudgetStatus of(double spent, double budget) {
    if (budget <= 0) return onTrack;
    if (spent > budget) return over;
    final f = spent / budget;
    if (f > nearFrom) return nearLimit;
    if (f >= closeFrom) return close;
    return onTrack;
  }

  /// The ring or bar colour: [normal] (the brand colour where it is drawn) while on track, amber when getting close,
  /// red above 85% and when over.
  Color color(BuildContext context, {required Color normal}) => switch (this) {
        onTrack => normal,
        close => context.brand.warn,
        nearLimit || over => Theme.of(context).colorScheme.error,
      };
}

/// Fades [color] from the last status colour to the new one (instantly with "reduce animations" on).
class StatusColorBuilder extends StatelessWidget {
  final Color color;
  final Widget Function(BuildContext context, Color color) builder;
  const StatusColorBuilder({super.key, required this.color, required this.builder});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: color),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium,
        curve: Motion.curve,
        builder: (c, v, _) => builder(c, v ?? color),
      );
}
