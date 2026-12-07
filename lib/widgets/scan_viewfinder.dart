// The scan processing view over the captured photo: corner brackets that draw in, a gentle scanning line while OCR and AI run, then a success check.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Wraps the captured [child] (the photo). [scanning]: the line sweeps and the brackets breathe; [done]: a check
/// pops in. Decoration only (the step list says what is happening); with reduce animations everything is still and
/// the check simply appears. It never holds up the scan: it only draws over the photo.
class ScanViewfinder extends StatefulWidget {
  final Widget child;
  final bool scanning, done;
  const ScanViewfinder({super.key, required this.child, required this.scanning, this.done = false});

  static const sweep = Duration(milliseconds: 1600);

  @override
  State<ScanViewfinder> createState() => _ScanViewfinderState();
}

class _ScanViewfinderState extends State<ScanViewfinder> with SingleTickerProviderStateMixin {
  late final _line = AnimationController(vsync: this, duration: ScanViewfinder.sweep);

  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  void _sync() {
    if (widget.scanning && !widget.done && !_reduce) {
      if (!_line.isAnimating) _line.repeat(reverse: true);
    } else {
      _line.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ScanViewfinder old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final cs = Theme.of(context).colorScheme;
    final reduce = _reduce;
    final showLine = widget.scanning && !widget.done && !reduce;
    return Stack(fit: StackFit.passthrough, children: [
      widget.child,
      Positioned.fill(
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              // The brackets draw in from the corners once.
              tween: Tween(begin: reduce ? 1 : 0, end: 1),
              duration: reduce ? Duration.zero : Motion.medium,
              curve: Motion.curve,
              builder: (context, drawn, _) => AnimatedBuilder(
                animation: _line,
                builder: (context, _) => CustomPaint(
                  painter: ViewfinderPainter(
                    drawn: drawn,
                    line: showLine ? Curves.easeInOut.transform(_line.value) : null,
                    // The brackets breathe a little while scanning (2 dp in and out).
                    inset: Space.m + (showLine ? 2 * (1 - (_line.value - 0.5).abs() * 2) : 0),
                    color: brand.fill,
                    edge: KeihiColors.ink.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      // The success check, once the receipt has been read.
      Positioned.fill(
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: Center(
              child: AnimatedScale(
                scale: widget.done ? 1 : 0,
                duration: reduce ? Duration.zero : Motion.medium,
                curve: reduce ? Curves.linear : Curves.easeOutBack,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(color: brand.fill, shape: BoxShape.circle, boxShadow: Shadows.floating(cs.brightness)),
                  child: Icon(Icons.check_rounded, size: 44, color: brand.onFill),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Four corner brackets ([drawn] 0 to 1 of their length) [inset] from the edges, and an optional scanning line at
/// [line] (0 top to 1 bottom) with a soft glow trailing it.
class ViewfinderPainter extends CustomPainter {
  final double drawn, inset;
  final double? line;
  final Color color, edge;
  ViewfinderPainter({required this.drawn, required this.line, required this.inset, required this.color, required this.edge});

  static const arm = 28.0, stroke = 4.0;

  /// The three points of each bracket (arm end, corner, arm end), for [size].
  static List<List<Offset>> brackets(Size size, double inset, double drawn) {
    final a = arm * drawn;
    final l = inset, t = inset, r = size.width - inset, b = size.height - inset;
    return [
      [Offset(l, t + a), Offset(l, t), Offset(l + a, t)],
      [Offset(r - a, t), Offset(r, t), Offset(r, t + a)],
      [Offset(r, b - a), Offset(r, b), Offset(r - a, b)],
      [Offset(l + a, b), Offset(l, b), Offset(l, b - a)],
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn > 0) {
      for (final pts in brackets(size, inset, drawn)) {
        final path = Path()
          ..moveTo(pts[0].dx, pts[0].dy)
          ..lineTo(pts[1].dx, pts[1].dy)
          ..lineTo(pts[2].dx, pts[2].dy);
        Paint p(Color c, double w) => Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        // A dark edge under the accent keeps the brackets visible on light paper and dark tables.
        canvas.drawPath(path, p(edge, stroke + 2));
        canvas.drawPath(path, p(color, stroke));
      }
    }
    final y0 = line;
    if (y0 != null) {
      final top = inset, bottom = size.height - inset;
      final y = top + (bottom - top) * y0;
      final glow = Rect.fromLTRB(inset, y - 24, size.width - inset, y);
      canvas.drawRect(
          glow,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.35)],
            ).createShader(glow));
      canvas.drawLine(
          Offset(inset + 4, y),
          Offset(size.width - inset - 4, y),
          Paint()
            ..color = color
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(ViewfinderPainter old) =>
      old.drawn != drawn || old.line != line || old.inset != inset || old.color != color || old.edge != edge;
}
