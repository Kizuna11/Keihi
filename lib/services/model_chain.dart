// UC06: tries AI models in order until one returns valid JSON; decides when to move on to the next model.
import 'dart:async';
import 'dart:convert';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

/// Calls one AI model by name and returns its raw reply text (expected to be a JSON object).
/// Throws on errors. Real calls go to Gemini (or Groq); tests pass a fake.
typedef ModelCall = Future<String?> Function(String model);

/// An HTTP error from a model we call ourselves (Groq), so the status code is known.
class AiHttpException implements Exception {
  final int statusCode;
  final String message;
  const AiHttpException(this.statusCode, this.message);

  @override
  String toString() => 'AiHttpException($statusCode): $message';
}

/// The reply was not a JSON object.
class BadJsonException implements Exception {
  final String reply;
  const BadJsonException(this.reply);

  @override
  String toString() => 'BadJsonException: ${reply.length > 80 ? reply.substring(0, 80) : reply}';
}

enum AiErrorKind {
  rateLimited, // 429 / quota: try the next model, and skip this one for a while
  overloaded, // 503 / unavailable: try the next model
  timeout, // try the next model
  badJson, // try the next model
  modelNotFound, // 404, e.g. a wrong or retired model name: try the next model
  other, // bad request, invalid image, blocked content...: stop and use the regex fallback
}

/// Firebase AI Logic only gives us the exception type and the server's message, so 503 and 404 are
/// recognised from the message text.
AiErrorKind classifyAiError(Object e) {
  if (e is TimeoutException) return AiErrorKind.timeout;
  if (e is BadJsonException || e is FormatException) return AiErrorKind.badJson;
  if (e is QuotaExceeded) return AiErrorKind.rateLimited;
  if (e is AiHttpException) {
    return switch (e.statusCode) {
      429 => AiErrorKind.rateLimited,
      503 => AiErrorKind.overloaded,
      404 => AiErrorKind.modelNotFound,
      _ => AiErrorKind.other,
    };
  }
  if (e is ServerException) {
    final m = e.message.toLowerCase();
    if (m.contains('quota') || m.contains('exhausted') || m.contains('rate limit') || m.contains('429')) {
      return AiErrorKind.rateLimited;
    }
    if (m.contains('overloaded') || m.contains('unavailable') || m.contains('503')) return AiErrorKind.overloaded;
    if (m.contains('not found') || m.contains('not_found') || m.contains('is not supported for')) {
      return AiErrorKind.modelNotFound;
    }
  }
  return AiErrorKind.other;
}

/// A short, readable reason for an AI error, shown on the review screen so a setup problem
/// (App Check, a disabled API, a wrong model name) is easy to spot.
String describeAiError(Object e) {
  final m = e.toString().toLowerCase();
  if (m.contains('app check') || m.contains('appcheck')) return 'Firebase App Check turned the request down.';
  if (m.contains('permission') || m.contains('403') || m.contains('forbidden')) {
    return 'Firebase turned the request down (permissions or App Check).';
  }
  if (m.contains('has not been used') || m.contains('is disabled') || m.contains('not enabled')) {
    return 'The AI API is not enabled for this Firebase project.';
  }
  return switch (classifyAiError(e)) {
    AiErrorKind.rateLimited => 'The AI quota is used up for now.',
    AiErrorKind.overloaded => 'The AI service is overloaded.',
    AiErrorKind.timeout => 'The AI took too long to answer.',
    AiErrorKind.badJson => 'The AI reply could not be read.',
    AiErrorKind.modelNotFound => 'The AI model was not found.',
    AiErrorKind.other => _shorten(e.toString()),
  };
}

String _shorten(String s) {
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.length > 120 ? '${s.substring(0, 120)}...' : s;
}

/// What the chain produced: the model that answered and its JSON, or why nothing did.
class ChainResult {
  final String? model;
  final Map<String, dynamic>? json;
  final bool allBusy; // every model failed with a "try the next one" error, or was cooling down
  final String error; // describeAiError of the last error, '' on success or when every model was cooling down
  const ChainResult.success(String this.model, Map<String, dynamic> this.json)
      : allBusy = false,
        error = '';
  const ChainResult.failed({required this.allBusy, this.error = ''})
      : model = null,
        json = null;

  bool get ok => json != null;
}

/// The ordered model list plus what this app session has learned: which model worked last
/// (tried first next time) and which models hit a quota (skipped until their cooldown ends).
class ModelChain {
  final List<String> models;
  final Duration cooldown;
  final DateTime Function() now;
  String? _lastWorking;
  final _coolingUntil = <String, DateTime>{};

  ModelChain(this.models, {this.cooldown = const Duration(seconds: 60), DateTime Function()? now})
      : now = now ?? DateTime.now;

  String? get lastWorking => _lastWorking;

  /// The last model that worked first, then the rest in list order.
  List<String> get order => [
        if (_lastWorking != null && models.contains(_lastWorking)) _lastWorking!,
        for (final m in models)
          if (m != _lastWorking) m,
      ];

  bool isCoolingDown(String model) {
    final until = _coolingUntil[model];
    return until != null && now().isBefore(until);
  }

  /// Tries each model in [order] with [call]. Stops at the first valid JSON object, or at an error that
  /// another model would not fix (see [AiErrorKind.other]).
  Future<ChainResult> run(ModelCall call) async {
    var error = '';
    for (final model in order) {
      if (isCoolingDown(model)) continue;
      try {
        final reply = await call(model);
        final decoded = jsonDecode(reply ?? '');
        if (decoded is! Map<String, dynamic>) throw BadJsonException(reply ?? '');
        _lastWorking = model;
        return ChainResult.success(model, decoded);
      } catch (e) {
        final kind = classifyAiError(e);
        error = describeAiError(e);
        debugPrint('AI model $model failed ($kind): $e');
        if (kind == AiErrorKind.rateLimited) _coolingUntil[model] = now().add(cooldown);
        if (kind == AiErrorKind.other) return ChainResult.failed(allBusy: false, error: error);
      }
    }
    return ChainResult.failed(allBusy: true, error: error);
  }
}
