// A full-width main button that shrinks into a round spinner while its action runs and turns into a check when it succeeds.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'motion.dart';

enum MorphState { idle, busy, done }

/// The label shows when [state] is idle; busy shows a spinner and done a check, both in a 56 dp circle in the
/// brand fill. It can't be pressed while busy or done. With "reduce animations" on it changes at once.
class MorphButton extends StatelessWidget {
  final MorphState state;
  final String label;
  final VoidCallback? onPressed;

  /// What screen readers say while busy and when done.
  final String busyLabel, doneLabel;
  const MorphButton(
      {super.key,
      required this.state,
      required this.label,
      required this.onPressed,
      this.busyLabel = 'Please wait',
      this.doneLabel = 'Done'});

  static const circle = 56.0;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium;
    final idle = state == MorphState.idle;
    final Widget child = switch (state) {
      MorphState.idle => Text(label, key: const ValueKey('label'), textAlign: TextAlign.center),
      MorphState.busy => Semantics(
          key: const ValueKey('busy'),
          label: busyLabel,
          child: SizedBox.square(
              dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: brand.onFill)),
        ),
      MorphState.done => Semantics(
          key: const ValueKey('done'),
          label: doneLabel,
          child: ExcludeSemantics(child: Icon(Icons.check_rounded, size: 28, color: brand.onFill)),
        ),
    };
    return LayoutBuilder(
      builder: (context, c) => Center(
        child: AnimatedContainer(
          duration: duration,
          curve: Motion.curve,
          // Only the width animates; the height is 56 dp in every state (more if a large font needs it).
          width: idle ? c.maxWidth : circle,
          child: PressScale(
            child: FilledButton(
              onPressed: idle ? onPressed : null,
              style: FilledButton.styleFrom(
                // Keep the brand colour while busy and done, so the button visibly changes shape, not colour.
                disabledBackgroundColor: idle ? null : brand.fill,
                disabledForegroundColor: idle ? null : brand.onFill,
                padding: idle ? null : EdgeInsets.zero,
                minimumSize: const Size(circle, circle),
              ),
              child: AnimatedSwitcher(
                duration: duration,
                // While the button narrows, the outgoing label shrinks instead of overflowing.
                layoutBuilder: (current, previous) => Stack(alignment: Alignment.center, children: [
                  for (final p in previous) FittedBox(fit: BoxFit.scaleDown, child: p),
                  ?current,
                ]),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
