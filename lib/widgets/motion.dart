// Small motion helpers: spring presets, staggered list entrance, a press-scale for buttons and cards, and a fade between states.
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Spring presets for things that move between two states (a toggle's thumb). Run with
/// `controller.animateWith(SpringSimulation(Springs.snappy, from, to, velocity))`; jump straight to the end when
/// animations are reduced.
abstract final class Springs {
  /// Quick, with a small overshoot: a toggle's thumb.
  static const snappy = SpringDescription(mass: 1, stiffness: 500, damping: 26);

  /// Softer, with a little settle: a card sliding into place (the login form).
  static const gentle = SpringDescription(mass: 1, stiffness: 220, damping: 22);
}

/// Runs one staggered entrance for the [Stagger] items below it, once, when it first appears. Items built later
/// (scrolled back into view, or a new receipt arriving) just show. Give it a key to replay it, e.g. per month.
class StaggerScope extends StatefulWidget {
  final Widget child;
  const StaggerScope({super.key, required this.child});

  /// Only the first items animate; the rest show at once.
  static const maxItems = 8;
  static const step = Duration(milliseconds: 40), item = Duration(milliseconds: 250);
  static final total = step * (maxItems - 1) + item;

  @override
  State<StaggerScope> createState() => _StaggerScopeState();
}

class _StaggerScopeState extends State<StaggerScope> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: StaggerScope.total);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _StaggerClock(_c, child: widget.child);
}

class _StaggerClock extends InheritedWidget {
  final Animation<double> clock;
  const _StaggerClock(this.clock, {required super.child});

  @override
  bool updateShouldNotify(_StaggerClock old) => old.clock != clock;
}

/// Fades and slides up item [index] of a [StaggerScope] list, a little after the one before it.
class Stagger extends StatelessWidget {
  final int index;
  final Widget child;
  const Stagger({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final clock = context.dependOnInheritedWidgetOfExactType<_StaggerClock>()?.clock;
    // The same widgets before and after the animation (at the end they show the child as it is): returning the bare
    // child once it had ended rebuilt the child from scratch on the next setState, which dropped its state, e.g. a
    // text field's keyboard connection on the login screen's first tap.
    if (clock == null || index >= StaggerScope.maxItems) return child;
    final total = StaggerScope.total.inMilliseconds;
    final start = StaggerScope.step.inMilliseconds * index / total;
    final end = start + StaggerScope.item.inMilliseconds / total;
    // drive() adds no listeners until the transitions listen, so nothing leaks across rebuilds.
    final a = clock.drive(CurveTween(curve: Interval(start, end, curve: Motion.curve)));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: a.drive(Tween(begin: const Offset(0, 0.15), end: Offset.zero)), child: child),
    );
  }
}

/// Shrinks its child slightly while a finger is on it, as feedback that a button or card was pressed. It never
/// takes the tap itself, lets go once the finger starts scrolling, and stays still when animations are reduced.
class PressScale extends StatefulWidget {
  final Widget child;
  final double scale;
  const PressScale({super.key, required this.child, this.scale = 0.96});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  Offset? _down;

  void _set(Offset? p) {
    if ((_down == null) != (p == null)) setState(() => _down = p);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _set(e.position),
      onPointerMove: (e) {
        if (_down != null && (e.position - _down!).distance > kTouchSlop) _set(null);
      },
      onPointerUp: (_) => _set(null),
      onPointerCancel: (_) => _set(null),
      child: AnimatedScale(
        scale: _down != null && !reduce ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Fades between states (loading, empty, loaded). Give each state's child a different key.
class FadeSwitcher extends StatelessWidget {
  final Widget child;
  const FadeSwitcher({super.key, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium,
        switchInCurve: Motion.curve,
        layoutBuilder: (current, previous) =>
            Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
        child: child,
      );
}
