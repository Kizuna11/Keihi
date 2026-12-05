// UC05: checks a scan is worth sending to the AI: enough text, prices, not too dark, not blurry. Plain Dart.
import 'dart:typed_data';
import 'receipt_fallback.dart';

// ── Thresholds. Tune these with real receipts (see README "Scan quality check"). ──

/// Fewer non-space characters than this means OCR found almost nothing.
const kMinTextChars = 40;

/// Fewer text rows than this means OCR found almost nothing (a receipt has a store, items and a total).
const kMinTextLines = 3;

/// The photo is shrunk to this width before the brightness and sharpness checks (fast, and the same scale for
/// every photo, so the sharpness number means the same thing).
const kQualityImageWidth = 400;

/// Average brightness from 0 (black) to 255 (white). Below this the photo is too dark.
const kMinBrightness = 60.0;

/// Variance of the Laplacian (how much neighbouring pixels differ). Sharp printed text gives high values;
/// a blurry photo gives low values. Below this the photo counts as blurry.
const kMinSharpness = 60.0;

/// Average ML Kit line confidence (0 to 1). Below this the text was hard to read, so the photo counts as blurry.
const kMinOcrConfidence = 0.5;

/// If OCR read plenty of text with prices at this confidence or higher, the photo is clearly usable, so the
/// brightness and sharpness checks are skipped (they can misfire on receipts with lots of blank paper).
const kTrustOcrConfidence = 0.85;

enum ScanQuality { ok, tooLittleText, noAmounts, tooDark, blurry }

/// A short reason for the "check the photo" dialog.
String scanQualityMessage(ScanQuality q) => switch (q) {
      ScanQuality.ok => 'The photo looks good.',
      ScanQuality.tooLittleText => 'Very little text was found. Fit the whole receipt in the frame, close enough to read.',
      ScanQuality.noAmounts => 'No prices or totals were found. Make sure the amounts and the total are in the photo.',
      ScanQuality.tooDark => 'The photo is too dark. Use more even light, without flash glare.',
      ScanQuality.blurry => 'The photo looks blurry. Hold the phone steady and let it focus.',
    };

/// A greyscale image: one byte per pixel (0 black to 255 white), row by row.
class GreyImage {
  final Uint8List pixels;
  final int width, height;
  GreyImage(this.pixels, this.width, this.height) : assert(pixels.length == width * height);

  /// From RGBA bytes (as dart:ui gives them), using the usual luminance weights.
  factory GreyImage.fromRgba(Uint8List rgba, int width, int height) {
    final grey = Uint8List(width * height);
    for (var i = 0, p = 0; i < grey.length; i++, p += 4) {
      grey[i] = (0.299 * rgba[p] + 0.587 * rgba[p + 1] + 0.114 * rgba[p + 2]).round();
    }
    return GreyImage(grey, width, height);
  }
}

/// Mean pixel value, 0 to 255.
double averageBrightness(GreyImage img) {
  if (img.pixels.isEmpty) return 0;
  var sum = 0;
  for (final v in img.pixels) {
    sum += v;
  }
  return sum / img.pixels.length;
}

/// Variance of the 4-neighbour Laplacian (centre x 4 minus up, down, left, right) over the inner pixels.
double laplacianVariance(GreyImage img) {
  final w = img.width, h = img.height, p = img.pixels;
  if (w < 3 || h < 3) return 0;
  var sum = 0.0, sumSq = 0.0;
  var n = 0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final lap = 4 * p[i] - p[i - 1] - p[i + 1] - p[i - w] - p[i + w];
      sum += lap;
      sumSq += lap * lap;
      n++;
    }
  }
  final mean = sum / n;
  return sumSq / n - mean * mean;
}

int _textChars(String text) => text.replaceAll(RegExp(r'\s'), '').length;
int _textLines(String text) => text.split('\n').where((l) => l.trim().isNotEmpty).length;

/// Checks one scan after OCR, before the AI call. [ocrConfidence] is the average ML Kit line confidence, or null
/// if the plugin didn't give one. [image] is a small greyscale copy of the photo, or null if it couldn't be read.
/// Problems with the photo itself are reported first, because they are what the user can fix by retaking it.
ScanQuality checkScanQuality({required String text, double? ocrConfidence, GreyImage? image}) {
  final enoughText = _textChars(text) >= kMinTextChars && _textLines(text) >= kMinTextLines;
  final hasAmounts = amountsIn(text).isNotEmpty;
  final clearlyReadable = enoughText && hasAmounts && ocrConfidence != null && ocrConfidence >= kTrustOcrConfidence;
  if (image != null && !clearlyReadable) {
    if (averageBrightness(image) < kMinBrightness) return ScanQuality.tooDark;
    if (laplacianVariance(image) < kMinSharpness) return ScanQuality.blurry;
  }
  if (ocrConfidence != null && ocrConfidence < kMinOcrConfidence) return ScanQuality.blurry;
  if (!enoughText) return ScanQuality.tooLittleText;
  if (!hasAmounts) return ScanQuality.noAmounts;
  return ScanQuality.ok;
}
