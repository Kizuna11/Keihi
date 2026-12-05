// Tests for the AI model chain (UC06) with a fake model call: no network, no Firebase.
import 'dart:async';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/services/model_chain.dart';

const _ok = '{"isReceipt": true, "store": "KFC", "total": 18.9}';

/// A fake provider: each model name maps to a reply, or to an error to throw. Records the call order.
class FakeModels {
  final Map<String, Object> behaviour;
  final calls = <String>[];
  FakeModels(this.behaviour);

  Future<String?> call(String model) async {
    calls.add(model);
    final b = behaviour[model];
    if (b is String) return b;
    throw b ?? StateError('no behaviour for $model');
  }
}

void main() {
  test('first model throws 429 -> second model is used', () async {
    final chain = ModelChain(['a', 'b', 'c']);
    final fake = FakeModels({'a': QuotaExceeded('Quota exceeded'), 'b': _ok, 'c': _ok});
    final r = await chain.run(fake.call);
    expect(r.ok, isTrue);
    expect(r.model, 'b');
    expect(r.json!['store'], 'KFC');
    expect(fake.calls, ['a', 'b']);
  });

  test('every model fails -> no result and allBusy, so the caller uses the regex fallback', () async {
    final chain = ModelChain(['a', 'b', 'c']);
    final fake = FakeModels({
      'a': QuotaExceeded('Quota exceeded'),
      'b': ServerException('The model is overloaded. Please try again later.'),
      'c': TimeoutException('45s'),
    });
    final r = await chain.run(fake.call);
    expect(r.ok, isFalse);
    expect(r.allBusy, isTrue);
    expect(fake.calls, ['a', 'b', 'c']);
  });

  test('invalid image / bad request -> no retry on the next model', () async {
    final chain = ModelChain(['a', 'b']);
    final fake = FakeModels({'a': ServerException('Unable to process input image.'), 'b': _ok});
    final r = await chain.run(fake.call);
    expect(r.ok, isFalse);
    expect(r.allBusy, isFalse);
    expect(fake.calls, ['a']);
  });

  test('invalid JSON -> next model', () async {
    final chain = ModelChain(['a', 'b']);
    final fake = FakeModels({'a': 'Sure! Here is the receipt: {store: KFC', 'b': _ok});
    final r = await chain.run(fake.call);
    expect(r.model, 'b');
    expect(fake.calls, ['a', 'b']);
  });

  test('a JSON reply that is not an object (or empty) -> next model', () async {
    final chain = ModelChain(['a', 'b', 'c']);
    final fake = FakeModels({'a': '[1, 2]', 'b': '', 'c': _ok});
    expect((await chain.run(fake.call)).model, 'c');
  });

  test('a wrong model name (404) -> next model', () async {
    final chain = ModelChain(['typo-model', 'b']);
    final fake = FakeModels({
      'typo-model': ServerException('models/typo-model is not found for API version v1beta'),
      'b': _ok,
    });
    expect((await chain.run(fake.call)).model, 'b');
  });

  test('a model that returned 429 is skipped for 60 seconds', () async {
    var clock = DateTime(2026, 12, 6, 10);
    final chain = ModelChain(['a', 'b'], now: () => clock);
    final fake = FakeModels({'a': QuotaExceeded('Quota exceeded'), 'b': _ok});

    await chain.run(fake.call); // a fails with 429, b works
    fake.calls.clear();
    fake.behaviour['b'] = ServerException('The model is overloaded.');

    clock = clock.add(const Duration(seconds: 59));
    var r = await chain.run(fake.call);
    expect(fake.calls, ['b'], reason: 'a is still cooling down');
    expect(r.allBusy, isTrue);

    fake.calls.clear();
    fake.behaviour['a'] = _ok;
    clock = clock.add(const Duration(seconds: 2)); // 61 s after the 429
    r = await chain.run(fake.call);
    expect(r.model, 'a');
  });

  test('the last model that worked is tried first next time', () async {
    final chain = ModelChain(['a', 'b', 'c']);
    final fake = FakeModels({'a': TimeoutException('45s'), 'b': _ok, 'c': _ok});
    await chain.run(fake.call);
    expect(chain.lastWorking, 'b');
    expect(chain.order, ['b', 'a', 'c']);

    fake.calls.clear();
    await chain.run(fake.call);
    expect(fake.calls, ['b']);
  });

  test('errors are classified as described', () {
    expect(classifyAiError(QuotaExceeded('quota')), AiErrorKind.rateLimited);
    expect(classifyAiError(ServerException('Resource has been exhausted')), AiErrorKind.rateLimited);
    expect(classifyAiError(ServerException('Request contains an invalid argument.')), AiErrorKind.other);
    expect(classifyAiError(ServerException('RESOURCE_EXHAUSTED')), AiErrorKind.rateLimited);
    expect(classifyAiError(ServerException('The service is currently unavailable.')), AiErrorKind.overloaded);
    expect(classifyAiError(const AiHttpException(429, 'rate limit')), AiErrorKind.rateLimited);
    expect(classifyAiError(const AiHttpException(503, 'over capacity')), AiErrorKind.overloaded);
    expect(classifyAiError(const AiHttpException(400, 'bad request')), AiErrorKind.other);
    expect(classifyAiError(const FormatException('x')), AiErrorKind.badJson);
  });
}
