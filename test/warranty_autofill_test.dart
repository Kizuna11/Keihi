// Tests for the warranty date read from a scan: the AI's answer is checked, then the Review page starts with it.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/parsed_receipt.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/review_page.dart';
import 'package:keihi/services/gemini_service.dart';
import 'package:keihi/services/model_chain.dart';

const _ocr = 'TECH STORE\nLAPTOP 14IN 3299.00\nTOTAL RM 3299.00\nWARRANTY 24 MONTHS';

Future<ParsedReceipt> _parse(String json) => GeminiService.parseWith(ModelChain(['a']), (m) async => json, _ocr);

void main() {
  final receipt = DateTime(2026, 12, 24);

  group('GeminiService.warrantyEnd', () {
    test('a real date after the receipt date is kept (the time of day dropped)', () {
      expect(GeminiService.warrantyEnd('2028-12-24', receipt), DateTime(2028, 12, 24));
      expect(GeminiService.warrantyEnd('2027-01-07T10:30:00', receipt), DateTime(2027, 1, 7));
      expect(GeminiService.warrantyEnd('2026-12-24', receipt), DateTime(2026, 12, 24), reason: 'the receipt day itself is fine');
    });

    test('a date before the receipt date gives null', () {
      expect(GeminiService.warrantyEnd('2026-12-23', receipt), isNull);
      expect(GeminiService.warrantyEnd('2020-01-01', receipt), isNull);
    });

    test('more than 10 years ahead gives null', () {
      expect(GeminiService.warrantyEnd('2036-12-24', receipt), DateTime(2036, 12, 24), reason: 'exactly 10 years is kept');
      expect(GeminiService.warrantyEnd('2036-12-25', receipt), isNull);
      expect(GeminiService.warrantyEnd('2126-12-24', receipt), isNull);
    });

    test('garbage or null gives null', () {
      for (final raw in [null, '', 'null', '24 months', '24/12/2028', 'soon', 12, true]) {
        expect(GeminiService.warrantyEnd(raw, receipt), isNull, reason: '$raw');
      }
    });

    test('with no receipt date, today is the start', () {
      final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
      String ymd(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
      expect(GeminiService.warrantyEnd(ymd(today), null), today);
      expect(GeminiService.warrantyEnd(ymd(today.add(const Duration(days: 365))), null), today.add(const Duration(days: 365)));
      expect(GeminiService.warrantyEnd(ymd(today.subtract(const Duration(days: 1))), null), isNull);
      expect(GeminiService.warrantyEnd(ymd(DateTime(today.year + 11, today.month, today.day)), null), isNull);
    });
  });

  group('the AI answer', () {
    test('warrantyUntil comes through to the parsed receipt', () async {
      final p = await _parse('{"isReceipt": true, "store": "Tech Store", "date": "2026-12-24", "total": 3299.0, '
          '"category": "Electronics", "payment": "Cash", "warrantyUntil": "2028-12-24", "items": []}');
      expect(p.fromAi, isTrue);
      expect(p.warrantyUntil, DateTime(2028, 12, 24));
      expect(p.copyWith(category: 'Shopping').warrantyUntil, DateTime(2028, 12, 24), reason: 'copyWith keeps it');
    });

    test('an older answer without warrantyUntil, or with null, still parses', () async {
      for (final extra in ['', ', "warrantyUntil": null']) {
        final p = await _parse('{"isReceipt": true, "store": "Tech Store", "date": "2026-12-24", "total": 3299.0, '
            '"category": "Electronics", "payment": "Cash", "items": []$extra}');
        expect(p.fromAi, isTrue, reason: extra);
        expect(p.total, 3299.0);
        expect(p.warrantyUntil, isNull);
      }
    });

    test('a warranty before the receipt date is dropped', () async {
      final p = await _parse('{"isReceipt": true, "store": "Tech Store", "date": "2026-12-24", "total": 3299.0, '
          '"category": "Electronics", "payment": "Cash", "warrantyUntil": "2025-12-24", "items": []}');
      expect(p.warrantyUntil, isNull);
    });
  });

  group('the Review page starts with', () {
    test('the parsed warranty when the receipt has one', () {
      expect(initialWarranty(null, ParsedReceipt(total: 10, warrantyUntil: DateTime(2028, 12, 24))), DateTime(2028, 12, 24));
    });

    test('null when the receipt has none', () {
      expect(initialWarranty(null, const ParsedReceipt(total: 10)), isNull);
      expect(initialWarranty(null, null), isNull, reason: 'Add expense');
    });

    test('the saved warranty when editing', () {
      final t = Txn(store: 'Tech Store', amount: 10, date: DateTime(2026, 12, 24), category: 'Electronics', warrantyUntil: DateTime(2027, 6, 1));
      expect(initialWarranty(t, null), DateTime(2027, 6, 1));
    });
  });
}
