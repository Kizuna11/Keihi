// Tests for ReceiptPhotos: photos kept on the phone per account and transaction, shrunk, and deleted.
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:keihi/services/receipt_photos.dart';

void main() {
  late Directory tmp;
  late ReceiptPhotos photos;
  late File big;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('keihi_photos');
    photos = ReceiptPhotos(baseDir: () async => tmp);
    big = File('${tmp.path}/scan.jpg')
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 2400, height: 3200)..clear(img.ColorRgb8(255, 255, 255))));
  });

  tearDown(() => tmp.delete(recursive: true));

  test('shrinkJpeg keeps the longest side at most kPhotoMaxSide', () {
    final out = img.decodeJpg(shrinkJpeg(big.readAsBytesSync())!)!;
    expect(out.height, kPhotoMaxSide);
    expect(out.width, 1200);
  });

  test('shrinkJpeg returns null for bytes that are not an image', () {
    expect(shrinkJpeg(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('a saved photo is found by account and transaction, and deleted', () async {
    expect(await photos.save('u1', 't1', big), isTrue);
    expect(await photos.photoFor('u1', 't1'), isNotNull);
    expect(await photos.photoFor('u2', 't1'), isNull); // another account on the same phone
    await photos.delete('u1', 't1');
    expect(await photos.photoFor('u1', 't1'), isNull);
  });

  test('deleteAll removes every photo of one account only', () async {
    await photos.save('u1', 't1', big);
    await photos.save('u2', 't2', big);
    await photos.deleteAll('u1');
    expect(await photos.photoFor('u1', 't1'), isNull);
    expect(await photos.photoFor('u2', 't2'), isNotNull);
  });

  test('saving a file that is not an image fails quietly', () async {
    final junk = File('${tmp.path}/junk.jpg')..writeAsBytesSync([1, 2, 3]);
    expect(await photos.save('u1', 't1', junk), isFalse);
  });
}
