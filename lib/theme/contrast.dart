// WCAG contrast helpers: the ratio between two colours, and the worst ratio of a text colour over several backgrounds.
import 'package:flutter/painting.dart';

/// The WCAG 2 contrast ratio between [a] and [b] (1 to 21). Both are treated as opaque.
double contrastRatio(Color a, Color b) {
  final la = a.withValues(alpha: 1).computeLuminance();
  final lb = b.withValues(alpha: 1).computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// The lowest contrast of [fg] against any of [backgrounds] (for example both ends of a gradient). A translucent
/// [fg] is blended over each background first, as it would be drawn.
double minContrast(Color fg, Iterable<Color> backgrounds) {
  var worst = double.infinity;
  for (final bg in backgrounds) {
    final r = contrastRatio(Color.alphaBlend(fg, bg), bg);
    if (r < worst) worst = r;
  }
  return worst;
}

/// Normal text needs at least this much contrast (WCAG AA).
const kTextContrast = 4.5;

/// [preferred] if it reaches [min] against every one of [backgrounds]; otherwise whichever of [fallbacks] (INK and
/// cream by default) has the best worst-case contrast.
Color readableOn(Iterable<Color> backgrounds, Color preferred,
    {double min = kTextContrast, List<Color> fallbacks = const [Color(0xFF3F3D3B), Color(0xFFEDEAE4)]}) {
  if (minContrast(preferred, backgrounds) >= min) return preferred;
  var best = fallbacks.first;
  for (final c in fallbacks.skip(1)) {
    if (minContrast(c, backgrounds) > minContrast(best, backgrounds)) best = c;
  }
  return best;
}

/// A softer version of [base] for secondary text: [base] at [alpha], raised in 5% steps up to fully opaque until it
/// reaches [min] against every one of [backgrounds] (checked as drawn, blended over each).
Color mutedOn(Iterable<Color> backgrounds, Color base, {double alpha = 0.8, double min = kTextContrast}) {
  for (var a = alpha; a < 1; a += 0.05) {
    final c = base.withValues(alpha: a);
    if (minContrast(c, backgrounds) >= min) return c;
  }
  return base.withValues(alpha: 1);
}
