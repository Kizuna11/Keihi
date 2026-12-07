// UC03: capture a receipt with Google's ML Kit document scanner (edge detection, crop, perspective fix, clean-up).
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'app_lock.dart';

/// Opens the document scanner for one page and returns the scanned JPEG, or null if the user cancelled.
/// With [galleryImport] the scanner shows its gallery button, so a photo already on the phone gets the same
/// crop, straightening and clean-up as a live scan (ML Kit can't be handed a photo directly).
/// Throws when the scanner can't run (no Google Play services, module not available, plugin error),
/// so the caller can fall back to the plain camera or gallery picker.
Future<File?> scanReceiptDocument({bool galleryImport = false}) async {
  final scanner = DocumentScanner(
    options: DocumentScannerOptions(
      documentFormats: const {DocumentFormat.jpeg},
      mode: ScannerMode.full, // edge detection, crop, perspective correction and image clean-up filters
      pageLimit: 1,
      isGalleryImport: galleryImport,
    ),
  );
  try {
    final result = await AppLock.instance.outside(scanner.scanDocument); // the app lock waits for the scanner
    final paths = result.images ?? const <String>[];
    return paths.isEmpty ? null : File(paths.first);
  } on PlatformException catch (e) {
    if (isScannerCancel(e)) return null;
    rethrow;
  } finally {
    try {
      await scanner.close();
    } catch (_) {}
  }
}

/// The plugin reports the user pressing back or close as an error with this message.
bool isScannerCancel(PlatformException e) => (e.message ?? '').toLowerCase().contains('cancel');
