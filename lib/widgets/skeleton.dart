// Loading placeholders: grey boxes with a gentle pulse (still when animations are reduced), and the Ledger's skeleton.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Shows [skeleton] while [loading], then cross-fades to the content built by [builder].
class SkeletonSwitcher extends StatelessWidget {
  final bool loading;
  final Widget skeleton;
  final WidgetBuilder builder;
  const SkeletonSwitcher({super.key, required this.loading, required this.skeleton, required this.builder});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium,
        child: loading
            ? KeyedSubtree(key: const ValueKey('skeleton'), child: skeleton)
            : KeyedSubtree(key: const ValueKey('content'), child: builder(context)),
      );
}

/// Fades its child between 45% and 100% opacity, slowly, to show that something is loading.
class Pulse extends StatefulWidget {
  final Widget child;
  const Pulse({super.key, required this.child});

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: _c.drive(Tween(begin: 0.45, end: 1.0).chain(CurveTween(curve: Curves.easeInOut))), child: widget.child);
}

/// A grey rounded placeholder block.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius? radius; // null: Radii.small
  final Color? color;
  const SkeletonBox({super.key, this.width, required this.height, this.radius, this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: color ?? Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: radius ?? Radii.small),
      );
}

/// The Ledger's shape while it loads for the first time: the header, the stat tiles and a few transaction rows.
class LedgerSkeleton extends StatelessWidget {
  const LedgerSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final onHero = brand.onHero.withValues(alpha: 0.15);
    Widget row() => Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s),
          child: Row(children: [
            const SkeletonBox(width: 40, height: 40, radius: BorderRadius.all(Radius.circular(20))),
            const SizedBox(width: Space.m),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonBox(width: 140, height: 14),
                SizedBox(height: Space.s),
                SkeletonBox(width: 90, height: 12),
              ]),
            ),
            const SkeletonBox(width: 64, height: 14),
          ]),
        );
    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: Pulse(
          child: ListView(physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft, end: Alignment.bottomRight)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    Space.m, MediaQuery.paddingOf(context).top + Space.m, Space.m, Space.l + Radii.l + Space.m),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    SkeletonBox(width: 44, height: 44, radius: const BorderRadius.all(Radius.circular(22)), color: onHero),
                    const SizedBox(width: Space.m),
                    SkeletonBox(width: 120, height: 20, color: onHero),
                  ]),
                  const SizedBox(height: Space.l),
                  SkeletonBox(width: 150, height: 16, color: onHero),
                  const SizedBox(height: Space.s),
                  SkeletonBox(width: 220, height: 44, color: onHero),
                  const SizedBox(height: Space.m),
                  SkeletonBox(height: 10, color: onHero),
                ]),
              ),
            ),
            Transform.translate(
              offset: Offset(0, -Radii.l),
              child: Container(
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: Radii.sheetTop),
                padding: const EdgeInsets.fromLTRB(Space.m, Space.l, Space.m, 0),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: SkeletonBox(height: 88, radius: Radii.medium)),
                    const SizedBox(width: Space.s),
                    Expanded(child: SkeletonBox(height: 88, radius: Radii.medium)),
                  ]),
                  const SizedBox(height: Space.l),
                  for (var i = 0; i < 4; i++) row(),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
