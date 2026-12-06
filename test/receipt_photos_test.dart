// Tests for ReceiptPhotos: the path helper, photo and PDF copies per account, and the delete and Undo rules.
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:keihi/services/receipt_photos.dart';

void main() {
  late Directory tmp;
  late ReceiptPhotos photos;
  late File big, pdf;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('keihi_photos');
    photos = ReceiptPhotos(baseDir: () async => tmp);
    big = File('${tmp.path}/scan.jpg')
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 2400, height: 3200)..clear(img.ColorRgb8(255, 255, 255))));
    pdf = File('${tmp.path}/e-receipt.pdf')..writeAsStringSync('%PDF-1.7 test');
  });

  tearDown(() => tmp.delete(recursive: true));

  group('path helper', () {
    test('photos and PDFs live under receipts/{uid}/{transaction id}', () {
      expect(receiptFilePath('/docs', 'u1', 't1', ReceiptFileKind.photo), '/docs/receipts/u1/t1.jpg');
      expect(receiptFilePath('/docs', 'u1', 't1', ReceiptFileKind.pdf), '/docs/receipts/u1/t1.pdf');
    });

    test('different accounts get different folders', () {
      expect(receiptFilePath('/d', 'u1', 't', ReceiptFileKind.photo),
          isNot(receiptFilePath('/d', 'u2', 't', ReceiptFileKind.photo)));
    });
  });

  group('compression', () {
    test('the longest side becomes kPhotoMaxSide (1280), keeping the shape', () {
      final out = img.decodeJpg(shrinkJpeg(big.readAsBytesSync())!)!;
      expect(out.height, 1280);
      expect(out.width, 960);
    });

    test('a small photo is not enlarged', () {
      final small = img.encodeJpg(img.Image(width: 600, height: 800));
      final out = img.decodeJpg(shrinkJpeg(small)!)!;
      expect((out.width, out.height), (600, 800));
    });

    test('bytes that are not an image give null', () {
      expect(shrinkJpeg(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  group('saving and finding', () {
    test('a saved photo is found by account and transaction', () async {
      expect(await photos.save('u1', 't1', big), isTrue);
      final saved = await photos.fileFor('u1', 't1');
      expect(saved?.$2, ReceiptFileKind.photo);
      expect(saved?.$1.path, endsWith('t1.jpg'));
      expect(await photos.fileFor('u2', 't1'), isNull); // another account on the same phone
    });

    test('a saved PDF is kept byte for byte', () async {
      expect(await photos.savePdf('u1', 't2', pdf), isTrue);
      final saved = await photos.fileFor('u1', 't2');
      expect(saved?.$2, ReceiptFileKind.pdf);
      expect(saved!.$1.readAsStringSync(), '%PDF-1.7 test');
    });

    test('a file that is not an image fails quietly and saves nothing', () async {
      final junk = File('${tmp.path}/junk.jpg')..writeAsBytesSync([1, 2, 3]);
      expect(await photos.save('u1', 't1', junk), isFalse);
      expect(await photos.fileFor('u1', 't1'), isNull);
    });

    test('a missing PDF fails quietly', () async {
      expect(await photos.savePdf('u1', 't1', File('${tmp.path}/missing.pdf')), isFalse);
    });
  });

  group('delete and restore rules', () {
    test('deleting a transaction removes its photo and its PDF', () async {
      await photos.save('u1', 't1', big);
      await photos.savePdf('u1', 't1', pdf);
      await photos.delete('u1', 't1');
      expect(await photos.fileFor('u1', 't1'), isNull);
    });

    test('deleting one transaction keeps the others', () async {
      await photos.save('u1', 'a', big);
      await photos.save('u1', 'b', big);
      await photos.delete('u1', 'a');
      expect(await photos.fileFor('u1', 'b'), isNotNull);
    });

    test('swipe-delete then Undo keeps the file for the restored transaction', () async {
      await photos.save('u1', 't1', big);
      await photos.afterSwipeDelete('u1', 't1', undone: true);
      expect(await photos.fileFor('u1', 't1'), isNotNull);
    });

    test('swipe-delete without Undo removes the file', () async {
      await photos.savePdf('u1', 't1', pdf);
      await photos.afterSwipeDelete('u1', 't1', undone: false);
      expect(await photos.fileFor('u1', 't1'), isNull);
    });

    test('deleting a transaction with no file does nothing', () async {
      await photos.delete('u1', 'none');
      await photos.afterSwipeDelete('u1', 'none', undone: false);
      expect(await photos.fileFor('u1', 'none'), isNull);
    });

    test('account deletion removes every file of that account only', () async {
      await photos.save('u1', 't1', big);
      await photos.savePdf('u1', 't2', pdf);
      await photos.save('u2', 't3', big);
      await photos.deleteAll('u1');
      expect(await photos.fileFor('u1', 't1'), isNull);
      expect(await photos.fileFor('u1', 't2'), isNull);
      expect(await photos.fileFor('u2', 't3'), isNotNull);
    });
  });
}
