// Tests for the scan quality check (UC05) with fixed OCR texts and small generated greyscale images.
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/services/scan_quality.dart';

const _receipt = 'KEDAI RUNCIT AH SENG\n'
    'MILO 1KG   25.90\n'
    'ROTI GARDENIA   4.50\n'
    'TOTAL   RM 30.40\n'
    'CASH   50.00';

/// Every pixel computed by [f].
GreyImage _image(int w, int h, int Function(int x, int y) f) {
  final p = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      p[y * w + x] = f(x, y).clamp(0, 255);
    }
  }
  return GreyImage(p, w, h);
}

/// Sharp black-and-white text-like stripes on a light page: bright and sharp.
GreyImage _sharp({int light = 230, int dark = 20}) => _image(60, 40, (x, y) => (x ~/ 2).isEven ? light : dark);

/// A smooth left-to-right ramp: bright enough but no edges at all, like a badly blurred photo.
GreyImage _blurred() => _image(60, 40, (x, y) => 120 + x);

/// Sharp stripes, but all very dark.
GreyImage _dark() => _sharp(light: 45, dark: 5);

void main() {
  group('measurements', () {
    test('averageBrightness of a flat image is its value', () {
      expect(averageBrightness(_image(10, 10, (x, y) => 100)), 100);
    });

    test('laplacianVariance is 0 for a flat image and for a straight ramp', () {
      expect(laplacianVariance(_image(10, 10, (x, y) => 128)), 0);
      expect(laplacianVariance(_blurred()), closeTo(0, 1e-9));
    });

    test('laplacianVariance is high for sharp stripes', () {
      expect(laplacianVariance(_sharp()), greaterThan(kMinSharpness * 10));
    });

    test('laplacianVariance is 0 for images too small to measure', () {
      expect(laplacianVariance(_image(2, 2, (x, y) => x * 200)), 0);
    });

    test('GreyImage.fromRgba uses luminance weights', () {
      final rgba = Uint8List.fromList([255, 255, 255, 255, 0, 0, 0, 255, 255, 0, 0, 255]);
      final g = GreyImage.fromRgba(rgba, 3, 1);
      expect(g.pixels, [255, 0, 76]);
    });
  });

  group('checkScanQuality', () {
    test('a clear receipt is ok', () {
      expect(checkScanQuality(text: _receipt, image: _sharp()), ScanQuality.ok);
      expect(checkScanQuality(text: _receipt), ScanQuality.ok); // no image: text checks only
    });

    test('too little text', () {
      expect(checkScanQuality(text: 'TOTAL 5.00', image: _sharp()), ScanQuality.tooLittleText);
      expect(checkScanQuality(text: 'ONE VERY LONG LINE OF TEXT WITH NO BREAKS AT ALL 12.00'),
          ScanQuality.tooLittleText, reason: 'enough characters but only one line');
    });

    test('no amounts', () {
      expect(checkScanQuality(text: 'HAPPY BIRTHDAY\nLove you mum\nSee you on Sunday at the park'),
          ScanQuality.noAmounts);
    });

    test('too dark', () {
      expect(checkScanQuality(text: _receipt, image: _dark()), ScanQuality.tooDark);
    });

    test('blurry from the image', () {
      expect(checkScanQuality(text: _receipt, image: _blurred()), ScanQuality.blurry);
    });

    test('blurry from low OCR confidence, even without an image', () {
      expect(checkScanQuality(text: _receipt, ocrConfidence: 0.3), ScanQuality.blurry);
    });

    test('photo problems are reported before text problems', () {
      expect(checkScanQuality(text: 'x', image: _dark()), ScanQuality.tooDark);
    });

    test('confident OCR of a full receipt skips the image checks', () {
      expect(checkScanQuality(text: _receipt, ocrConfidence: 0.95, image: _blurred()), ScanQuality.ok);
      expect(checkScanQuality(text: _receipt, ocrConfidence: 0.95, image: _dark()), ScanQuality.ok);
    });

    test('middling confidence still runs the image checks', () {
      expect(checkScanQuality(text: _receipt, ocrConfidence: 0.7, image: _dark()), ScanQuality.tooDark);
    });

    test('every result has a message', () {
      for (final q in ScanQuality.values) {
        expect(scanQualityMessage(q), isNotEmpty);
      }
    });
  });
}
