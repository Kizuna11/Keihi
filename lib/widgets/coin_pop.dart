// The save moment: the gold coin from the app icon pops up from Save, flies to the month total (or the Ledger tab) and drops in.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/keihi_theme.dart';

/// Places the coin can start from or land on.
enum CoinSlot { source, total, nav }

/// Marks [child] as a place for the coin: the Save button (source), the Ledger's month total, or the Ledger tab.
class CoinTarget extends StatefulWidget {
  final CoinSlot slot;
  final Widget child;
  const CoinTarget({super.key, required this.slot, required this.child});

  static final _targets = <CoinSlot, _CoinTargetState>{};

  /// Where [slot] is on screen right now, or null if it isn't showing (not built, on a hidden tab, or scrolled off).
  static Rect? rectOf(CoinSlot slot) {
    final s = _targets[slot];
    if (s == null || !s.mounted || !TickerMode.valuesOf(s.context).enabled) return null;
    final box = s.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final screen = Offset.zero & MediaQuery.sizeOf(s.context);
    return screen.contains(rect.center) ? rect : null;
  }

  @override
  State<CoinTarget> createState() => _CoinTargetState();
}

class _CoinTargetState extends State<CoinTarget> {
  @override
  void initState() {
    super.initState();
    CoinTarget._targets[widget.slot] = this;
  }

  @override
  void dispose() {
    if (CoinTarget._targets[widget.slot] == this) CoinTarget._targets.remove(widget.slot);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Plays the coin after a save. Call it once the save has started (it never waits for, or delays, saving or
/// navigation): it runs in the app's top overlay, ignores touches and is hidden from screen readers.
abstract final class CoinPop {
  static const duration = Duration(milliseconds: 900);
  static const size = 40.0;

  /// True for a moment after the coin lands, so the mascot can look happy.
  static final celebrating = ValueNotifier(false);

  static void launch(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      HapticFeedback.lightImpact();
      _celebrate();
      return;
    }
    final start = CoinTarget.rectOf(CoinSlot.source)?.center ??
        MediaQuery.sizeOf(context).bottomCenter(Offset.zero) - const Offset(0, 120);
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(builder: (_) => _CoinFlight(start: start, onDone: entry.remove));
    overlay.insert(entry);
  }

  static void _celebrate() {
    celebrating.value = true;
    Future.delayed(const Duration(milliseconds: 1200), () => celebrating.value = false);
  }
}

class _CoinFlight extends StatefulWidget {
  final Offset start;
  final VoidCallback onDone;
  const _CoinFlight({required this.start, required this.onDone});

  @override
  State<_CoinFlight> createState() => _CoinFlightState();
}

class _CoinFlightState extends State<_CoinFlight> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: CoinPop.duration);
  bool _landed = false;

  // Phases, as fractions of the 900 ms: pop up, fly, drop in.
  static const _popEnd = 0.22, _flyEnd = 0.78;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_landed && _c.value >= _flyEnd) {
        _landed = true;
        HapticFeedback.lightImpact();
        CoinPop._celebrate();
      }
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final top = widget.start - const Offset(0, 48);
              // Where it lands: the month total if it is on screen, else the Ledger tab, else it just fades up.
              final target =
                  (CoinTarget.rectOf(CoinSlot.total) ?? CoinTarget.rectOf(CoinSlot.nav))?.center;
              final end = target ?? top - const Offset(0, 160);
              Offset pos;
              double scale, opacity = 1;
              if (t < _popEnd) {
                final p = Curves.easeOutBack.transform(t / _popEnd);
                pos = Offset.lerp(widget.start, top, p)!;
                scale = lerpDouble(0.3, 1, p)!;
              } else if (t < _flyEnd) {
                final p = Curves.easeInOutCubic.transform((t - _popEnd) / (_flyEnd - _popEnd));
                // A gentle arc above the straight line.
                final control = Offset((top.dx + end.dx) / 2, math.min(top.dy, end.dy) - 120);
                pos = _bezier(top, control, end, p);
                scale = lerpDouble(1, 0.75, p)!;
              } else {
                final p = Curves.easeIn.transform((t - _flyEnd) / (1 - _flyEnd));
                pos = end + Offset(0, 10 * p);
                scale = lerpDouble(0.75, 0.2, p)!;
                opacity = 1 - p;
              }
              return Stack(children: [
                Positioned(
                  left: pos.dx - CoinPop.size / 2,
                  top: pos.dy - CoinPop.size / 2,
                  child: Opacity(
                    opacity: opacity.clamp(0, 1).toDouble(),
                    child: Transform.scale(scale: scale, child: const Coin()),
                  ),
                ),
              ]);
            },
          ),
        ),
      );

  static Offset _bezier(Offset a, Offset c, Offset b, double t) =>
      a * ((1 - t) * (1 - t)) + c * (2 * (1 - t) * t) + b * (t * t);
}

/// The gold coin from the app icon (decorative).
class Coin extends StatelessWidget {
  final double size;
  const Coin({super.key, this.size = CoinPop.size});

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: const CoinPainter()));
}

class CoinPainter extends CustomPainter {
  const CoinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r * 0.94,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.2, -0.3),
            radius: 0.8,
            colors: [KeihiColors.yellowLight, KeihiColors.coin],
          ).createShader(rect));
    canvas.drawCircle(c, r * 0.94, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.12
      ..color = const Color(0xFFF2B21A));
    canvas.drawCircle(c, r * 0.72, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.07
      ..color = const Color(0xCCFFF1A8));
    final tp = TextPainter(
      text: TextSpan(
          text: r'$',
          style: TextStyle(
              fontFamily: 'Figtree', fontSize: r * 1.07, fontWeight: FontWeight.w800, color: const Color(0xFFE39A00))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(CoinPainter old) => false;
}
