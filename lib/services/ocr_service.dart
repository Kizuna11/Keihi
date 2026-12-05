// On-device text recognition (Google ML Kit) that rebuilds the receipt row by row.
import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// What OCR read: the text row by row, and the average line confidence (0 to 1), or null if ML Kit gave none.
typedef OcrResult = ({String text, double? confidence});

/// UC05: on-device OCR with Google ML Kit.
class OcrService {
  Future<OcrResult> read(File image) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(InputImage.fromFile(image));
      return (text: layout(recognized), confidence: averageConfidence(recognized));
    } finally {
      recognizer.close();
    }
  }

  /// Mean of the per-line confidences ML Kit reports. Lines without one (null or 0) are ignored.
  static double? averageConfidence(RecognizedText r) {
    final values = [
      for (final b in r.blocks)
        for (final l in b.lines)
          if ((l.confidence ?? 0) > 0) l.confidence!
    ];
    return values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
  }

  /// ML Kit returns text in blocks, so a label ("TOTAL") and its amount ("23.40") often end up far apart.
  /// This puts lines that sit at the same height back on one row, left to right, like the printed receipt.
  static String layout(RecognizedText r) {
    final lines = [for (final b in r.blocks) ...b.lines]
      ..sort((a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));
    final rows = <List<TextLine>>[];
    for (final l in lines) {
      if (rows.isNotEmpty) {
        final ref = rows.last.first.boundingBox;
        final box = l.boundingBox;
        final tolerance = (ref.height < box.height ? ref.height : box.height) * 0.6;
        if ((box.center.dy - ref.center.dy).abs() <= tolerance) {
          rows.last.add(l);
          continue;
        }
      }
      rows.add([l]);
    }
    return [
      for (final row in rows)
        (row..sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left))).map((l) => l.text).join('   ')
    ].join('\n');
  }
}
