// Tests for checkPdf: the size and type checks before an e-receipt PDF is sent to Gemini.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/services/pdf_import.dart';

final _pdfHead = '%PDF-1.7\n'.codeUnits;

void main() {
  test('a normal PDF passes', () {
    expect(checkPdf(name: 'receipt.pdf', size: 250 * 1024, head: _pdfHead), isNull);
  });

  test('the extension check ignores case', () {
    expect(checkPdf(name: 'Shopee_Order.PDF', size: 1000, head: _pdfHead), isNull);
  });

  test('exactly 10 MB passes, one byte more is refused', () {
    expect(checkPdf(name: 'a.pdf', size: kMaxPdfBytes), isNull);
    expect(checkPdf(name: 'a.pdf', size: kMaxPdfBytes + 1), contains('The limit is 10 MB'));
  });

  test('a large file says how big it is', () {
    expect(checkPdf(name: 'scan.pdf', size: 25 * 1024 * 1024), 'This PDF is 25.0 MB. The limit is 10 MB.');
  });

  test('an empty file is refused', () {
    expect(checkPdf(name: 'a.pdf', size: 0), 'This PDF is empty.');
  });

  test('a file whose size is unknown is refused as unreadable', () {
    expect(checkPdf(name: 'a.pdf', size: null), contains("couldn't be read"));
  });

  test('a file that is not a PDF is refused, before its size is looked at', () {
    expect(checkPdf(name: 'photo.jpg', size: 100), contains("isn't a PDF"));
    expect(checkPdf(name: 'receipt.pdf.exe', size: 50 * 1024 * 1024), contains("isn't a PDF"));
  });

  test('a .pdf file without the PDF marker is refused as damaged', () {
    expect(checkPdf(name: 'fake.pdf', size: 5, head: 'hello'.codeUnits), contains('damaged'));
    expect(checkPdf(name: 'short.pdf', size: 3, head: '%PD'.codeUnits), contains('damaged'));
  });

  test('without the head, only the name and size are checked', () {
    expect(checkPdf(name: 'a.pdf', size: 10), isNull);
  });
}
