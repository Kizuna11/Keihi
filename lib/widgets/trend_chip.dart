// A small chip next to the month total: an arrow and the change against the same days of last month.
import 'package:flutter/material.dart';
import '../models/month_trend.dart';
import '../theme/keihi_theme.dart';

/// Spending going down is shown positively (the good status colour); going up stays neutral INK, never alarming.
/// The chip is a solid surface pill, so its text keeps its contrast on any header colour.
class TrendChip extends StatelessWidget {
  final MonthTrend trend;
  const TrendChip(this.trend, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = trend.down ? context.brand.good : cs.onSurface;
    return Semantics(
      label: trend.semantics,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 2),
        decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (!trend.same) ...[
            Icon(trend.down ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, size: 14, color: fg),
            const SizedBox(width: 2),
          ],
          Flexible(
            child: Text(trend.label,
                style: money(Theme.of(context).textTheme.labelMedium)?.copyWith(color: fg, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

/// A tiny line of daily totals (oldest to newest), for the Daily average card. Decoration only: the card's numbers
/// are what screen readers hear.
class Sparkline extends StatelessWidget {
  final List<double> values;
  final double height;
  const Sparkline(this.values, {super.key, this.height = 24});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: SparklinePainter(values, line: cs.onSurfaceVariant, dot: cs.onSurface)),
      ),
    );
  }
}

class SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color line, dot;
  SparklinePainter(this.values, {required this.line, required this.dot});

  /// The points for [size]: evenly spaced, the highest value at the top, zero at the bottom (2 dp inset).
  static List<Offset> points(List<double> values, Size size) {
    if (values.isEmpty) return const [];
    final hi = values.reduce((a, b) => a > b ? a : b);
    const inset = 2.0;
    final h = size.height - inset * 2;
    final step = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    return [
      for (var i = 0; i < values.length; i++)
        Offset(i * step, inset + h - (hi <= 0 ? 0 : values[i] / hi * h)),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = points(values, size);
    if (p.length < 2) return;
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    for (final o in p.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(p.last, 2.5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(SparklinePainter old) =>
      old.line != line || old.dot != dot || old.values.length != values.length || !_same(old.values, values);

  static bool _same(List<double> a, List<double> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
