// Keihi's mascot: the winking face from the app icon, drawn with CustomPaint, in four expressions with an optional blink.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

enum MascotExpression { wink, happy, sleepy, worried }

/// The app icon's face: a white circle with a charcoal outline, a tilted pill-shaped left eye and a chevron wink.
/// It is decoration only, so screen readers skip it; the text next to it says what is going on.
/// [blink] blinks the open eyes every few seconds, unless the system asks to reduce animations.
class Mascot extends StatefulWidget {
  final double size;
  final MascotExpression expression;
  final bool blink;
  const Mascot({super.key, this.size = 96, this.expression = MascotExpression.wink, this.blink = false});

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  // One blink (about 160 ms) every 4 seconds.
  late final _blink = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    final animate = widget.blink && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_blink.isAnimating) {
      _blink.repeat();
    } else if (!animate && _blink.isAnimating) {
      _blink
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: MascotPainter(widget.expression, blink: _blink),
          ),
        ),
      );
}

/// Paints the face. Feature coordinates are in face radii from the centre, taken from the icon's SVG.
class MascotPainter extends CustomPainter {
  final MascotExpression expression;
  final Animation<double>? blink;
  MascotPainter(this.expression, {this.blink}) : super(repaint: blink);

  /// How open the eyes are (1 open, near 0 shut) at [t] in the blink cycle: shut briefly at the end of it.
  static double openness(double t) {
    if (t < 0.96) return 1;
    return (1 - math.sin((t - 0.96) / 0.04 * math.pi)).clamp(0.1, 1).toDouble();
  }

  static const _leftEye = Offset(-0.366, -0.025), _rightEye = Offset(0.18, -0.24);
  static const _tilt = -25 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    // The outline is drawn half outside the circle, so leave room for it.
    final r = size.shortestSide / 2 / 1.04;
    final ink = Paint()
      ..color = KeihiColors.charcoal
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = KeihiColors.charcoal;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(Offset.zero, r, Paint()..color = KeihiColors.offWhite);
    canvas.drawCircle(Offset.zero, r, ink..strokeWidth = math.max(2, 0.069 * r));
    // The icon shows the face zoomed in, so the features are drawn larger (f) and nudged towards the centre.
    canvas.translate(0.06 * r, 0.04 * r);
    final f = r * 1.35;

    Offset p(double x, double y) => Offset(x * f, y * f);
    final open = openness(blink?.value ?? 0);
    void pill(Offset c, {double h = 0.372}) {
      canvas.save();
      canvas.translate(c.dx * f, c.dy * f);
      canvas.rotate(_tilt);
      final w = 0.173 * f;
      final height = math.max(w * 0.5, h * f * open);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: height), Radius.circular(w / 2)),
          fill);
      canvas.restore();
    }

    void line(Path path, double width) => canvas.drawPath(path, ink..strokeWidth = math.max(1.5, width * f));
    void closedEye(Offset c) => line(
        Path()
          ..moveTo((c.dx - 0.11) * f, c.dy * f)
          ..quadraticBezierTo(c.dx * f, (c.dy + 0.1) * f, (c.dx + 0.11) * f, c.dy * f),
        0.08);

    switch (expression) {
      case MascotExpression.wink:
        pill(_leftEye);
        line(
            Path()
              ..moveTo(p(0.198, -0.378).dx, p(0.198, -0.378).dy)
              ..lineTo(p(0.072, -0.195).dx, p(0.072, -0.195).dy)
              ..lineTo(p(0.283, -0.145).dx, p(0.283, -0.145).dy),
            0.109);
      case MascotExpression.happy:
        pill(_leftEye);
        pill(_rightEye);
        line(
            Path()
              ..moveTo(p(-0.36, 0.28).dx, p(-0.36, 0.28).dy)
              ..quadraticBezierTo(p(-0.08, 0.6).dx, p(-0.08, 0.6).dy, p(0.22, 0.26).dx, p(0.22, 0.26).dy),
            0.08);
      case MascotExpression.sleepy:
        closedEye(_leftEye);
        closedEye(_rightEye);
        canvas.drawCircle(p(-0.06, 0.36), 0.06 * f, ink..strokeWidth = math.max(1.5, 0.06 * f));
      case MascotExpression.worried:
        pill(_leftEye, h: 0.28);
        pill(_rightEye, h: 0.28);
        // Brows raised towards the middle.
        line(Path()..moveTo(p(-0.56, -0.26).dx, p(-0.56, -0.26).dy)..lineTo(p(-0.3, -0.38).dx, p(-0.3, -0.38).dy), 0.06);
        line(Path()..moveTo(p(0.04, -0.54).dx, p(0.04, -0.54).dy)..lineTo(p(0.32, -0.46).dx, p(0.32, -0.46).dy), 0.06);
        line(
            Path()
              ..moveTo(p(-0.32, 0.44).dx, p(-0.32, 0.44).dy)
              ..quadraticBezierTo(p(-0.08, 0.26).dx, p(-0.08, 0.26).dy, p(0.16, 0.42).dx, p(0.16, 0.42).dy),
            0.08);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MascotPainter old) => old.expression != expression || old.blink != blink;
}
