// Keeps each saved receipt's photo (or imported PDF) on this phone only, as proof for LHDN tax relief claims.
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Longest side of a kept photo. Small print stays readable; a receipt is usually 100-250 KB.
const kPhotoMaxSide = 1280;

/// JPEG quality of a kept photo.
const kPhotoQuality = 70;

/// The kinds of receipt file kept for a transaction: a photo, or the imported e-receipt PDF.
enum ReceiptFileKind { photo, pdf }

/// Where a transaction's receipt file lives: [base]/receipts/[uid]/[txnId].jpg (or .pdf). One folder per account,
/// so two accounts on one phone never mix and deleting an account removes only its own files.
String receiptFilePath(String base, String uid, String txnId, ReceiptFileKind kind) =>
    '$base/receipts/$uid/$txnId.${kind == ReceiptFileKind.photo ? 'jpg' : 'pdf'}';

/// Receipt files live in the app's private folder (see [receiptFilePath]): other apps can't read them, they are
/// never uploaded, and they are removed when the app is uninstalled. Every method swallows errors, so a file
/// problem never blocks or fails saving a transaction. [baseDir] is for tests.
class ReceiptPhotos {
  final Future<Directory> Function() baseDir;
  ReceiptPhotos({Future<Directory> Function()? baseDir}) : baseDir = baseDir ?? getApplicationDocumentsDirectory;

  static final instance = ReceiptPhotos();

  Future<File> _file(String uid, String txnId, ReceiptFileKind kind) async =>
      File(receiptFilePath((await baseDir()).path, uid, txnId, kind));

  /// Saves a smaller JPEG copy of [photo] for transaction [txnId]. The work runs in a background isolate.
  /// Returns false if anything fails.
  Future<bool> save(String uid, String txnId, File photo) async {
    try {
      final bytes = await compute(shrinkJpeg, await photo.readAsBytes());
      if (bytes == null) return false;
      return await _write(await _file(uid, txnId, ReceiptFileKind.photo), bytes);
    } catch (_) {
      return false;
    }
  }

  /// UC04 (PDF import): keeps the imported PDF itself for transaction [txnId]. Returns false if anything fails.
  Future<bool> savePdf(String uid, String txnId, File pdf) async {
    try {
      return await _write(await _file(uid, txnId, ReceiptFileKind.pdf), await pdf.readAsBytes());
    } catch (_) {
      return false;
    }
  }

  Future<bool> _write(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return true;
  }

  /// The kept photo of transaction [txnId], or null if there is none on this phone.
  Future<File?> photoFor(String uid, String txnId) => _existing(uid, txnId, ReceiptFileKind.photo);

  /// The kept receipt file of transaction [txnId] (its photo, or else its PDF) and its kind, or null.
  Future<(File, ReceiptFileKind)?> fileFor(String uid, String txnId) async {
    for (final kind in ReceiptFileKind.values) {
      final f = await _existing(uid, txnId, kind);
      if (f != null) return (f, kind);
    }
    return null;
  }

  Future<File?> _existing(String uid, String txnId, ReceiptFileKind kind) async {
    try {
      final file = await _file(uid, txnId, kind);
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  /// Deletes the receipt files (photo and PDF) of transaction [txnId].
  Future<void> delete(String uid, String txnId) async {
    for (final kind in ReceiptFileKind.values) {
      try {
        final file = await _file(uid, txnId, kind);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  /// After a swipe-delete: the file stays while Undo is offered; Undo brings the transaction back under the
  /// same id, so the file matches it again. Only when the Undo chance passes ([undone] false) is it deleted.
  Future<void> afterSwipeDelete(String uid, String txnId, {required bool undone}) async {
    if (!undone) await delete(uid, txnId);
  }

  /// Deletes every kept receipt file of [uid] (account deletion). Logging out keeps them.
  Future<void> deleteAll(String uid) async {
    try {
      final dir = Directory('${(await baseDir()).path}/receipts/$uid');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}

/// [bytes] (any format the image package reads) as a JPEG no larger than [kPhotoMaxSide], or null if it can't
/// be decoded. Top level so it can run in an isolate with compute.
Uint8List? shrinkJpeg(Uint8List bytes) {
  var image = img.decodeImage(bytes);
  if (image == null) return null;
  image = img.bakeOrientation(image); // phone photos store their rotation separately
  if (image.width > kPhotoMaxSide || image.height > kPhotoMaxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: kPhotoMaxSide, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: kPhotoMaxSide, interpolation: img.Interpolation.average);
  }
  return img.encodeJpg(image, quality: kPhotoQuality);
}
