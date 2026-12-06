// Page transitions that keep Android's own animation but give a page being pushed an opaque background, so the page under it doesn't show through.
import 'package:flutter/material.dart';

/// Wraps [inner] (Android's predictive-back / fade-forwards transition by default) without changing its timing, its
/// animation or the previous page's slide. While a page is being pushed, it sits on the theme's scaffold colour,
/// because the inner transition fades the page in from transparent and the old page would show through it. While
/// it is popped (back button or a back swipe) the background is clear, so the page underneath slides back into
/// view as before.
class OpaquePageTransitionsBuilder extends PageTransitionsBuilder {
  final PageTransitionsBuilder inner;
  const OpaquePageTransitionsBuilder(this.inner);

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      _PushBackdrop(
        animation: animation,
        child: inner.buildTransitions<T>(route, context, animation, secondaryAnimation, child),
      );
}

/// The scaffold colour behind [child] unless the route is going away. The colour box is always there (only its
/// colour changes), so the page under it keeps its state.
class _PushBackdrop extends StatefulWidget {
  final Animation<double> animation;
  final Widget child;
  const _PushBackdrop({required this.animation, required this.child});

  @override
  State<_PushBackdrop> createState() => _PushBackdropState();
}

class _PushBackdropState extends State<_PushBackdrop> {
  bool get _leaving => widget.animation.status == AnimationStatus.reverse || widget.animation.isDismissed;

  void _onStatus(AnimationStatus _) => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(_PushBackdrop old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      old.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: _leaving ? Colors.transparent : Theme.of(context).scaffoldBackgroundColor,
        child: widget.child,
      );
}
