// Decodes and re-encodes photos with Flutter's own image codec: a small greyscale copy for the quality check,
// and the optional enhanced copy for OCR.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'image_enhance.dart';
import 'scan_quality.dart';

/// The photo shrunk to [width] pixels wide, in greyscale. Null if it can't be decoded, so the quality check
/// just skips the brightness and sharpness tests.
Future<GreyImage?> loadGreyThumbnail(File file, {int width = kQualityImageWidth}) async {
  try {
    final codec = await ui.instantiateImageCodec(await file.readAsBytes(), targetWidth: width);
    final image = (await codec.getNextFrame()).image;
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = rgba == null ? null : GreyImage.fromRgba(rgba.buffer.asUint8List(), image.width, image.height);
    image.dispose();
    codec.dispose();
    return result;
  } catch (_) {
    return null;
  }
}

/// Largest width the enhanced copy keeps (the same limit the gallery picker uses), to bound memory and time.
const kEnhanceMaxWidth = 2048;

/// A greyscale, contrast-stretched PNG copy of [file] in the temp folder, for OCR only (see [kEnhanceImage]).
/// Null if anything fails, so the caller just uses the original photo.
Future<File?> enhancedCopyForOcr(File file) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes());
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final codec =
        await descriptor.instantiateCodec(targetWidth: descriptor.width > kEnhanceMaxWidth ? kEnhanceMaxWidth : null);
    final source = (await codec.getNextFrame()).image;
    final rgba = await source.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = source.width, height = source.height;
    source.dispose();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    if (rgba == null) return null;

    final enhanced = stretchContrast(GreyImage.fromRgba(rgba.buffer.asUint8List(), width, height));
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(greyToRgba(enhanced), width, height, ui.PixelFormat.rgba8888, done.complete);
    final image = await done.future;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) return null;
    final out = File('${Directory.systemTemp.path}/keihi_ocr_${DateTime.now().millisecondsSinceEpoch}.png');
    return await out.writeAsBytes(png.buffer.asUint8List(), flush: true);
  } catch (_) {
    return null;
  }
}
