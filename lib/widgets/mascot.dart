// Keihi's mascot: the winking face from the app icon, drawn with CustomPaint, with expressions that blend smoothly.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// idle: both eyes open, slow blink. wink: the icon's face. happy: smile. reading: eyes sweep left and right.
/// worried: raised brows and a frown. hiding: eyes shut (password field). sleepy: eyes shut, small "o" mouth.
enum MascotExpression { idle, wink, happy, reading, worried, hiding, sleepy }

/// The numbers that make up one expression, so two expressions can be blended.
@immutable
class MascotPose {
  final double left, right; // eye openness: 1 open pill, 0 closed curve
  final double wink; // right eye: 0 pill, 1 chevron (the icon's wink)
  final double eyeLength; // pill length in face units
  final double lookX, lookY; // where the eyes look, in face units
  final double scan; // 1 = eyes sweep left and right (reading)
  final double mouth, smile; // mouth visibility; curve from -1 (frown) to 1 (smile)
  final double brows; // raised brows visibility
  final double o; // small round mouth visibility (sleepy)

  const MascotPose({
    this.left = 1,
    this.right = 1,
    this.wink = 0,
    this.eyeLength = 0.372,
    this.lookX = 0,
    this.lookY = 0,
    this.scan = 0,
    this.mouth = 0,
    this.smile = 0,
    this.brows = 0,
    this.o = 0,
  });

  static MascotPose of(MascotExpression e) => switch (e) {
        MascotExpression.idle => const MascotPose(),
        MascotExpression.wink => const MascotPose(wink: 1),
        MascotExpression.happy => const MascotPose(mouth: 1, smile: 1),
        MascotExpression.reading => const MascotPose(lookY: 0.05, scan: 1),
        MascotExpression.worried => const MascotPose(eyeLength: 0.28, mouth: 1, smile: -1, brows: 1),
        MascotExpression.hiding => const MascotPose(left: 0, right: 0, lookY: 0.06, mouth: 1, smile: 0.35),
        MascotExpression.sleepy => const MascotPose(left: 0, right: 0, o: 1),
      };

  static MascotPose lerp(MascotPose a, MascotPose b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return MascotPose(
      left: l(a.left, b.left),
      right: l(a.right, b.right),
      wink: l(a.wink, b.wink),
      eyeLength: l(a.eyeLength, b.eyeLength),
      lookX: l(a.lookX, b.lookX),
      lookY: l(a.lookY, b.lookY),
      scan: l(a.scan, b.scan),
      mouth: l(a.mouth, b.mouth),
      smile: l(a.smile, b.smile),
      brows: l(a.brows, b.brows),
      o: l(a.o, b.o),
    );
  }
}

/// The app icon's face: a white circle with a charcoal outline, a tilted pill-shaped left eye and a chevron wink.
/// It is decoration only, so screen readers skip it; the text next to it says what is going on.
/// Changing [expression] blends to the new face in 250 ms. The idle face blinks slowly; [blink] makes the other
/// faces blink too. With "reduce animations" on, the face changes at once and nothing moves.
class Mascot extends StatefulWidget {
  final double size;
  final MascotExpression expression;
  final bool blink;
  const Mascot({super.key, this.size = 96, this.expression = MascotExpression.wink, this.blink = false});

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with TickerProviderStateMixin {
  // One blink (160 ms) every 4 seconds. A timer starts each blink, so between blinks nothing is redrawn.
  static const blinkEvery = Duration(seconds: 4);
  late final _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  // The painter's blink cycle shuts the eyes between 0.96 and 1, so one run of _blink is one blink.
  late final _blinkCycle = _blink.drive(Tween(begin: 0.96, end: 1.0));
  Timer? _blinkTimer;
  // One left-right sweep of the eyes while reading.
  late final _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  late final _morph = AnimationController(vsync: this, duration: Motion.medium, value: 1);
  late MascotPose _from = MascotPose.of(widget.expression), _to = _from;

  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    if (old.expression != widget.expression) {
      _from = MascotPose.lerp(_from, _to, Motion.curve.transform(_morph.value));
      _to = MascotPose.of(widget.expression);
      if (_reduce) {
        _morph.value = 1;
      } else {
        _morph.forward(from: 0);
      }
    }
    _update();
  }

  void _run(AnimationController c, bool on) {
    if (on && !c.isAnimating) {
      c.repeat();
    } else if (!on && c.isAnimating) {
      c
        ..stop()
        ..value = 0;
    }
  }

  void _blinking(bool on) {
    if (on && _blinkTimer == null) {
      _blinkTimer = Timer.periodic(blinkEvery, (_) => _blink.forward(from: 0));
    } else if (!on && _blinkTimer != null) {
      _blinkTimer!.cancel();
      _blinkTimer = null;
      _blink.value = 0;
    }
  }

  void _update() {
    final reduce = _reduce;
    final e = widget.expression;
    _blinking(!reduce && (widget.blink || e == MascotExpression.idle));
    _run(_scan, !reduce && e == MascotExpression.reading);
    if (reduce && _morph.isAnimating) _morph.value = 1;
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blink.dispose();
    _scan.dispose();
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: MascotPainter(from: _from, to: _to, morph: _morph, blink: _blinkCycle, scan: _scan),
          ),
        ),
      );
}

/// Paints the face. Feature coordinates are in face radii from the centre, taken from the icon's SVG.
class MascotPainter extends CustomPainter {
  final MascotPose from, to;
  final Animation<double>? morph, blink, scan;
  MascotPainter({required this.from, MascotPose? to, this.morph, this.blink, this.scan})
      : to = to ?? from,
        super(repaint: Listenable.merge([morph, blink, scan]));

  /// A painter for one still expression.
  factory MascotPainter.still(MascotExpression e) => MascotPainter(from: MascotPose.of(e));

  /// How open the eyes are (1 open, near 0 shut) at [t] in the blink cycle: shut briefly at the end of it.
  static double openness(double t) {
    if (t < 0.96) return 1;
    return (1 - math.sin((t - 0.96) / 0.04 * math.pi)).clamp(0.1, 1).toDouble();
  }

  /// The pose being shown right now, part way between [from] and [to].
  MascotPose get pose => MascotPose.lerp(from, to, Motion.curve.transform(morph?.value ?? 1));

  static const _leftEye = Offset(-0.366, -0.025), _rightEye = Offset(0.18, -0.24);
  static const _tilt = -25 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final s = pose;
    // The outline is drawn half outside the circle, so leave room for it.
    final r = size.shortestSide / 2 / 1.04;
    Paint ink(double alpha, double width) => Paint()
      ..color = KeihiColors.charcoal.withValues(alpha: alpha.clamp(0, 1).toDouble())
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(Offset.zero, r, Paint()..color = KeihiColors.offWhite);
    canvas.drawCircle(Offset.zero, r, ink(1, math.max(2, 0.069 * r)));
    // The icon shows the face zoomed in, so the features are drawn larger (f) and nudged towards the centre.
    canvas.translate(0.06 * r, 0.04 * r);
    final f = r * 1.35;
    Offset p(double x, double y) => Offset(x * f, y * f);
    double w(double units) => math.max(1.5, units * f);

    final open = openness(blink?.value ?? 0);
    final look = Offset(s.lookX + s.scan * 0.09 * math.sin(2 * math.pi * (scan?.value ?? 0)), s.lookY);

    void pill(Offset c, double alpha) {
      if (alpha <= 0.01) return;
      canvas.save();
      canvas.translate((c.dx + look.dx) * f, (c.dy + look.dy) * f);
      canvas.rotate(_tilt);
      final width = 0.173 * f;
      final height = math.max(width * 0.5, s.eyeLength * f * open);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: width, height: height), Radius.circular(width / 2)),
          Paint()..color = KeihiColors.charcoal.withValues(alpha: alpha.clamp(0, 1).toDouble()));
      canvas.restore();
    }

    void closedEye(Offset c, double alpha) {
      if (alpha <= 0.01) return;
      final x = c.dx + look.dx, y = c.dy + look.dy;
      canvas.drawPath(
          Path()
            ..moveTo((x - 0.11) * f, y * f)
            ..quadraticBezierTo(x * f, (y + 0.1) * f, (x + 0.11) * f, y * f),
          ink(alpha, w(0.08)));
    }

    // Left eye: an open pill, or a closed curve.
    pill(_leftEye, s.left);
    closedEye(_leftEye, 1 - s.left);
    // Right eye: the icon's chevron wink, an open pill, or a closed curve.
    pill(_rightEye, (1 - s.wink) * s.right);
    closedEye(_rightEye, (1 - s.wink) * (1 - s.right));
    if (s.wink > 0.01) {
      final a = p(0.198, -0.378) + p(look.dx, look.dy),
          b = p(0.072, -0.195) + p(look.dx, look.dy),
          c = p(0.283, -0.145) + p(look.dx, look.dy);
      canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy)
            ..lineTo(c.dx, c.dy),
          ink(s.wink, w(0.109)));
    }
    // Brows raised towards the middle (worried).
    if (s.brows > 0.01) {
      final brow = ink(s.brows, w(0.06));
      canvas.drawLine(p(-0.56, -0.26), p(-0.3, -0.38), brow);
      canvas.drawLine(p(0.04, -0.54), p(0.32, -0.46), brow);
    }
    // Mouth: a curve from a frown (-1) to a smile (1).
    if (s.mouth > 0.01) {
      const flat = [Offset(-0.34, 0.36), Offset(-0.08, 0.36), Offset(0.19, 0.34)];
      const smile = [Offset(-0.36, 0.28), Offset(-0.08, 0.6), Offset(0.22, 0.26)];
      const frown = [Offset(-0.32, 0.44), Offset(-0.08, 0.26), Offset(0.16, 0.42)];
      final target = s.smile >= 0 ? smile : frown;
      final pts = [for (var i = 0; i < 3; i++) Offset.lerp(flat[i], target[i], s.smile.abs())!];
      canvas.drawPath(
          Path()
            ..moveTo(pts[0].dx * f, pts[0].dy * f)
            ..quadraticBezierTo(pts[1].dx * f, pts[1].dy * f, pts[2].dx * f, pts[2].dy * f),
          ink(s.mouth, w(0.08)));
    }
    if (s.o > 0.01) canvas.drawCircle(p(-0.06, 0.36), 0.06 * f, ink(s.o, w(0.06)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(MascotPainter old) =>
      old.from != from || old.to != to || old.morph != morph || old.blink != blink || old.scan != scan;
}
