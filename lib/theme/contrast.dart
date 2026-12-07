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
