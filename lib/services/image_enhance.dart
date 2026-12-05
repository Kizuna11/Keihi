// Optional pre-processing before OCR (UC05): greyscale and contrast stretch. Off by default; plain Dart.
import 'dart:typed_data';
import 'scan_quality.dart';

/// Set to true to give OCR a greyscale, contrast-boosted copy of the photo. Gemini still gets the original.
/// Off by default: compare on and off with the same receipts before switching it on (see README).
const kEnhanceImage = false;

/// The darkest and brightest share of pixels ignored when stretching, so a few specks of pure black or
/// glare don't stop the stretch.
const kStretchClip = 0.02;

/// Contrast stretch: maps the [kStretchClip] to (1 - [kStretchClip]) brightness range onto 0..255, so faded
/// grey print on grey paper becomes black on white. A flat image is returned unchanged.
GreyImage stretchContrast(GreyImage img, {double clip = kStretchClip}) {
  final n = img.pixels.length;
  if (n == 0) return img;
  final histogram = List<int>.filled(256, 0);
  for (final v in img.pixels) {
    histogram[v]++;
  }
  /// The first brightness at which more than (or, with [orEqual], at least) [share] of the pixels are covered.
  int level(double share, {bool orEqual = false}) {
    final target = share * n;
    var seen = 0;
    for (var v = 0; v < 256; v++) {
      seen += histogram[v];
      if (seen > target || (orEqual && seen >= target)) return v;
    }
    return 255;
  }

  final low = level(clip), high = level(1 - clip, orEqual: true);
  if (high <= low) return img;
  final scale = 255 / (high - low);
  final out = Uint8List(n);
  for (var i = 0; i < n; i++) {
    out[i] = ((img.pixels[i] - low) * scale).round().clamp(0, 255);
  }
  return GreyImage(out, img.width, img.height);
}

/// Grey pixels back to RGBA bytes (for encoding with dart:ui).
Uint8List greyToRgba(GreyImage img) {
  final rgba = Uint8List(img.pixels.length * 4);
  for (var i = 0, p = 0; i < img.pixels.length; i++, p += 4) {
    final v = img.pixels[i];
    rgba[p] = v;
    rgba[p + 1] = v;
    rgba[p + 2] = v;
    rgba[p + 3] = 255;
  }
  return rgba;
}
