// Keeps each saved receipt's photo on this phone only, as proof for LHDN tax relief claims (never uploaded).
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Longest side of a kept photo. Small print stays readable; a receipt is usually 150-400 KB.
const kPhotoMaxSide = 1600;

/// JPEG quality of a kept photo.
const kPhotoQuality = 80;

/// Photos live in the app's private folder at receipts/{uid}/{transaction id}.jpg: other apps can't read them,
/// and they are removed when the app is uninstalled. [baseDir] is for tests.
class ReceiptPhotos {
  final Future<Directory> Function() baseDir;
  ReceiptPhotos({Future<Directory> Function()? baseDir}) : baseDir = baseDir ?? getApplicationDocumentsDirectory;

  static final instance = ReceiptPhotos();

  Future<Directory> _dir(String uid) async => Directory('${(await baseDir()).path}/receipts/$uid');

  Future<File> _file(String uid, String txnId) async => File('${(await _dir(uid)).path}/$txnId.jpg');

  /// Saves a smaller JPEG copy of [photo] for transaction [txnId]. The work runs in a background isolate.
  /// Returns false if anything fails (the transaction itself is already saved, so this never blocks saving).
  Future<bool> save(String uid, String txnId, File photo) async {
    try {
      final bytes = await compute(shrinkJpeg, await photo.readAsBytes());
      if (bytes == null) return false;
      final file = await _file(uid, txnId);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The kept photo of transaction [txnId], or null if there is none on this phone.
  Future<File?> photoFor(String uid, String txnId) async {
    try {
      final file = await _file(uid, txnId);
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> delete(String uid, String txnId) async {
    try {
      final file = await _file(uid, txnId);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// Deletes every kept photo of [uid] (account deletion).
  Future<void> deleteAll(String uid) async {
    try {
      final dir = await _dir(uid);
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
