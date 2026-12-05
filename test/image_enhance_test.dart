// Tests for the optional OCR pre-processing (contrast stretch) with small generated images.
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/services/image_enhance.dart';
import 'package:keihi/services/scan_quality.dart';

void main() {
  test('the flag is off by default', () {
    expect(kEnhanceImage, isFalse);
  });

  test('faded grey print on grey paper is stretched to the full range', () {
    // 100 pixels from 100 to 149: a low-contrast photo.
    final img = GreyImage(Uint8List.fromList([for (var i = 0; i < 100; i++) 100 + i ~/ 2]), 10, 10);
    final out = stretchContrast(img, clip: 0);
    expect(out.pixels.first, 0);
    expect(out.pixels.last, 255);
    expect(out.width, 10);
    expect(out.height, 10);
  });

  test('a few specks of glare do not stop the stretch', () {
    final pixels = [for (var i = 0; i < 100; i++) 100 + i ~/ 2]..[99] = 255;
    final out = stretchContrast(GreyImage(Uint8List.fromList(pixels), 10, 10), clip: 0.02);
    expect(out.pixels[50], greaterThan(100), reason: 'mid-grey moves towards white');
    expect(out.pixels[0], 0);
  });

  test('a flat image is returned unchanged', () {
    final img = GreyImage(Uint8List.fromList(List.filled(16, 128)), 4, 4);
    expect(stretchContrast(img).pixels, img.pixels);
  });

  test('greyToRgba writes opaque grey pixels', () {
    final rgba = greyToRgba(GreyImage(Uint8List.fromList([7, 200]), 2, 1));
    expect(rgba, [7, 7, 7, 255, 200, 200, 200, 255]);
  });
}
