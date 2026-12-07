// Loading placeholders: grey boxes with a shimmer (or a gentle pulse), still when animations are reduced; the Ledger's skeleton and a list skeleton.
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

/// A soft highlight that sweeps across its child (the placeholder boxes) from left to right, about once a second.
/// Own implementation (a ShaderMask over a moving gradient). Still, with no highlight, when animations are reduced.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  static const period = Duration(milliseconds: 1200);

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Shimmer.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final light = Theme.of(context).brightness == Brightness.light;
    final glow = light ? Colors.white : Colors.white.withValues(alpha: 0.5);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final x = -1.5 + _c.value * 3; // the highlight's centre, from off the left edge to off the right
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(x - 0.6, -0.2),
            end: Alignment(x + 0.6, 0.2),
            colors: [Colors.transparent, glow.withValues(alpha: glow.a * 0.55), Colors.transparent],
            stops: const [0, 0.5, 1],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

/// Rows like a list of transactions while a list loads: an optional card on top and [rows] rows. Read as "Loading".
class ListSkeleton extends StatelessWidget {
  final int rows;
  final bool card; // a total card on top (Transactions)
  final EdgeInsets padding;
  const ListSkeleton({super.key, this.rows = 6, this.card = false, this.padding = const EdgeInsets.all(Space.m)});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ExcludeSemantics(
          child: Shimmer(
            child: ListView(physics: const NeverScrollableScrollPhysics(), padding: padding, children: [
              if (card) ...[SkeletonBox(height: 96, radius: Radii.medium), const SizedBox(height: Space.m)],
              for (var i = 0; i < rows; i++) const SkeletonRow(),
            ]),
          ),
        ),
      );
}

/// One placeholder row: a round icon, two lines and an amount.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: Space.s),
        child: Row(children: [
          SkeletonBox(width: 40, height: 40, radius: BorderRadius.all(Radius.circular(20))),
          SizedBox(width: Space.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SkeletonBox(width: 140, height: 14),
              SizedBox(height: Space.s),
              SkeletonBox(width: 90, height: 12),
            ]),
          ),
          SkeletonBox(width: 64, height: 14),
        ]),
      );
}

/// A few text lines (insights, an answer being written), the last one shorter.
class LinesSkeleton extends StatelessWidget {
  final int lines;
  const LinesSkeleton({super.key, this.lines = 3});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ExcludeSemantics(
          child: Shimmer(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < lines; i++) ...[
                FractionallySizedBox(widthFactor: i == lines - 1 ? 0.6 : 1, child: const SkeletonBox(height: 12)),
                if (i < lines - 1) const SizedBox(height: Space.s),
              ],
            ]),
          ),
        ),
      );
}

/// Placeholder tiles in a row (Profile stats).
class TilesSkeleton extends StatelessWidget {
  final int count;
  final double height;
  const TilesSkeleton({super.key, this.count = 3, this.height = 76});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ExcludeSemantics(
          child: Shimmer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: Row(children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(width: Space.s),
                  Expanded(child: SkeletonBox(height: height, radius: Radii.medium)),
                ],
              ]),
            ),
          ),
        ),
      );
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
    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: Shimmer(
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
                  for (var i = 0; i < 4; i++) const SkeletonRow(),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
