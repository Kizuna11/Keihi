// UC04 (PDF import): picks an e-receipt PDF and checks its size and type before it is sent to Gemini.
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'app_lock.dart';

/// Largest PDF accepted (Gemini gets it inline, in one request).
const kMaxPdfBytes = 10 * 1024 * 1024;

/// Why a picked file can't be imported, or null if it looks like a PDF Keihi can send. [head] is the start of
/// the file, when it has been read: a real PDF starts with "%PDF-".
String? checkPdf({required String name, required int? size, List<int>? head}) {
  if (!name.toLowerCase().endsWith('.pdf')) return 'This file isn\'t a PDF. Choose a PDF e-receipt.';
  if (size == null) return 'This PDF couldn\'t be read. Try downloading it again.';
  if (size == 0) return 'This PDF is empty.';
  if (size > kMaxPdfBytes) {
    return 'This PDF is ${(size / (1024 * 1024)).toStringAsFixed(1)} MB. The limit is 10 MB.';
  }
  if (head != null && !_startsWithPdfMarker(head)) {
    return 'This file couldn\'t be read as a PDF. It may be damaged, or not really a PDF.';
  }
  return null;
}

bool _startsWithPdfMarker(List<int> head) {
  const marker = [0x25, 0x50, 0x44, 0x46, 0x2D]; // %PDF-
  if (head.length < marker.length) return false;
  for (var i = 0; i < marker.length; i++) {
    if (head[i] != marker[i]) return false;
  }
  return true;
}

/// A picked PDF that passed [checkPdf]: a local copy of the file and its bytes.
class PickedPdf {
  final File file;
  final String name;
  final Uint8List bytes;
  const PickedPdf(this.file, this.name, this.bytes);
}

/// A clear message for the user when the picked file can't be imported.
class PdfImportException implements Exception {
  final String message;
  const PdfImportException(this.message);

  @override
  String toString() => message;
}

/// Lets the user pick a PDF. Null if they cancelled; throws [PdfImportException] for a file that is too large,
/// empty, unreadable or not a PDF.
Future<PickedPdf?> pickReceiptPdf() async {
  final picked = await AppLock.instance
      .outside(() => FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf']));
  if (picked == null) return null;
  // Check the size first, so a huge file is refused before it is read into memory.
  final early = checkPdf(name: picked.name, size: picked.lengthSync() ?? await picked.length());
  if (early != null) throw PdfImportException(early);
  final Uint8List bytes;
  try {
    bytes = await picked.readAsBytes();
  } catch (_) {
    throw const PdfImportException('This PDF couldn\'t be read. Try downloading it again.');
  }
  final error = checkPdf(name: picked.name, size: bytes.length, head: bytes);
  if (error != null) throw PdfImportException(error);
  final path = picked.path;
  final file = path != null ? File(path) : await _writeTemp(bytes);
  return PickedPdf(file, picked.name, bytes);
}

Future<File> _writeTemp(Uint8List bytes) async {
  final dir = await getTemporaryDirectory();
  return File('${dir.path}/import_${DateTime.now().millisecondsSinceEpoch}.pdf').writeAsBytes(bytes, flush: true);
}
