// Tests for GeminiService.parseWith: the model chain plus the existing receipt check and regex fallback.
import 'dart:async';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/services/gemini_service.dart';
import 'package:keihi/services/model_chain.dart';

const _ocr = 'KEDAI RUNCIT\nMILO 1KG   25.90\nTOTAL   RM 25.90\nCASH   30.00';

void main() {
  test('the second model answers after a 429: its name is the source', () async {
    final chain = ModelChain(['a', 'b']);
    final p = await GeminiService.parseWith(chain, (m) async {
      if (m == 'a') throw QuotaExceeded('Quota exceeded');
      return '{"isReceipt": true, "store": "Kedai Runcit", "total": 25.9, "category": "groceries", '
          '"payment": "Cash", "items": [{"name": "Book", "qty": 1, "price": 25.9, "relief": "Lifestyle"}]}';
    }, _ocr, categories: ['Food', 'Groceries']);
    expect(p.source, 'b');
    expect(p.fromAi, isTrue);
    expect(p.aiBusy, isFalse);
    expect(p.total, 25.90);
    expect(p.totalInText, isTrue);
    expect(p.category, 'Groceries'); // the user's spelling is kept
    expect(p.items.single.relief, 'Lifestyle'); // tax relief tags still come through
  });

  test('all models fail -> regex fallback, marked busy', () async {
    final p = await GeminiService.parseWith(
        ModelChain(['a', 'b']), (m) async => throw TimeoutException('45s'), _ocr);
    expect(p.source, 'fallback');
    expect(p.fromAi, isFalse);
    expect(p.aiBusy, isTrue);
    expect(p.total, 25.90); // read from the TOTAL row by the regex fallback
    expect(p.store, 'KEDAI RUNCIT');
  });

  test('an invalid image error -> regex fallback straight away, not marked busy', () async {
    final calls = <String>[];
    final p = await GeminiService.parseWith(ModelChain(['a', 'b']), (m) async {
      calls.add(m);
      throw ServerException('Unable to process input image.');
    }, _ocr);
    expect(calls, ['a']);
    expect(p.source, 'fallback');
    expect(p.aiBusy, isFalse);
  });

  test('the receipt check still works: a non-receipt reply keeps its reason and source', () async {
    final p = await GeminiService.parseWith(ModelChain(['a']),
        (m) async => '{"isReceipt": false, "notReceiptReason": "This looks like a photo of food."}', _ocr);
    expect(p.isReceipt, isFalse);
    expect(p.notReceiptReason, 'This looks like a photo of food.');
    expect(p.source, 'a');
  });

  test('optional backup step (Groq) answers only after every Gemini model was busy', () async {
    final p = await GeminiService.parseWith(
        ModelChain(['a']), (m) async => throw QuotaExceeded('Quota exceeded'), _ocr,
        backupChain: ModelChain(['groq/x']), backupCall: (m) async => '{"isReceipt": true, "total": 25.9}');
    expect(p.source, 'groq/x');
    expect(p.fromAi, isTrue);
  });

  test('backup step is not used after an error another model would not fix', () async {
    var backupCalled = false;
    final p = await GeminiService.parseWith(
        ModelChain(['a']), (m) async => throw ServerException('Unable to process input image.'), _ocr,
        backupChain: ModelChain(['groq/x']), backupCall: (m) async {
      backupCalled = true;
      return '{}';
    });
    expect(backupCalled, isFalse);
    expect(p.source, 'fallback');
  });

  test('the relief list sent to Gemini is one short line per auto-taggable relief', () {
    final lines = reliefPromptLines(kReliefs);
    expect(lines, hasLength(kReliefs.where((r) => r.ai).length));
    expect(lines.any((l) => l.contains('Parents medical')), isFalse);
    expect(lines.first, '- Lifestyle: Books, e-books, magazines, newspapers, personal computer, laptop, smartphone or tablet');
    for (final l in lines) {
      expect(l.length, lessThan(140), reason: l);
      expect(l, isNot(contains('(up to')));
    }
  });

  test('a Gemini "None" or empty relief leaves the item untagged in the parsed receipt', () async {
    final p = await GeminiService.parseWith(ModelChain(['a']), (m) async {
      return '{"isReceipt": true, "total": 25.9, "items": ['
          '{"name": "Milo", "qty": 1, "price": 25.9, "relief": ""},'
          '{"name": "Socks", "qty": 1, "price": 9.9, "relief": "None"}]}';
    }, _ocr);
    expect(p.items.map((i) => i.relief), ['', '']);
  });

  test('a permission error is stopped at once and its reason reaches the review screen', () async {
    final p = await GeminiService.parseWith(ModelChain(['a', 'b']),
        (m) async => throw ServerException('Firebase App Check token is invalid. PERMISSION_DENIED'), _ocr);
    expect(p.source, 'fallback');
    expect(p.aiError, 'Firebase App Check turned the request down.');
  });

  test('every model busy: the last reason is kept', () async {
    final p = await GeminiService.parseWith(
        ModelChain(['a', 'b']), (m) async => throw TimeoutException('45s'), _ocr);
    expect(p.aiError, 'The AI took too long to answer.');
  });
}
