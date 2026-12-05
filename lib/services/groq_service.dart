// Optional Groq step for the AI chain (UC06), off by default. Sends the OCR text only, never the photo.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'model_chain.dart';

/// Set to true to try Groq after every Gemini model was busy, before the regex fallback.
const kUseGroq = false;

/// Read at build time from `--dart-define=GROQ_API_KEY=...`. Never write the key in source or commit it.
/// SECURITY: a key passed this way is compiled into the APK and anyone with the APK can extract it.
/// This is acceptable for a demo only; production use needs a backend (for example a Cloud Function)
/// that holds the key and calls Groq for the app.
const kGroqApiKey = String.fromEnvironment('GROQ_API_KEY');

/// Groq model name. Confirm it at https://console.groq.com/docs/models before use.
/// Only the OCR text is sent. Do not send the photo unless the chosen model is confirmed to accept images.
const kGroqModel = 'llama-3.3-70b-versatile';

/// The name used in the chain and shown as the source on the review screen.
const kGroqSource = 'groq/$kGroqModel';

/// Groq runs only when switched on and a key was provided; otherwise the step is skipped.
bool get groqEnabled => kUseGroq && kGroqApiKey.isNotEmpty;

/// Gemini gets a JSON schema; Groq gets this plain description of the same JSON object instead.
const _replyFormat = '''
No photo is attached: use the OCR text only.
Reply with one JSON object with these keys: isReceipt (boolean), notReceiptReason (string), store (string),
date (YYYY-MM-DD or null), totalLabel (string or null), total (number or null), category (string),
payment (string), receiptNo (string or null), serviceCharge (number or null), discount (number or null),
items (list of objects with name (string), qty (number), price (number), relief (string)).''';

/// One Groq chat call. Returns the reply text (a JSON object); throws [AiHttpException] on HTTP errors so the
/// chain can tell a 429 or 503 from other errors.
Future<String?> callGroq({required String instructions, required String prompt}) async {
  const timeout = Duration(seconds: 45);
  final client = HttpClient();
  try {
    final request =
        await client.postUrl(Uri.parse('https://api.groq.com/openai/v1/chat/completions')).timeout(timeout);
    request.headers.contentType = ContentType.json;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $kGroqApiKey');
    request.add(utf8.encode(jsonEncode({
      'model': kGroqModel,
      'temperature': 0,
      'response_format': {'type': 'json_object'},
      'messages': [
        {'role': 'system', 'content': instructions},
        {'role': 'user', 'content': '$prompt\n\n$_replyFormat'},
      ],
    })));
    final response = await request.close().timeout(timeout);
    final body = await response.transform(utf8.decoder).join().timeout(timeout);
    if (response.statusCode != 200) throw AiHttpException(response.statusCode, body);
    try {
      return (jsonDecode(body) as Map)['choices'][0]['message']['content'] as String?;
    } catch (_) {
      throw BadJsonException(body);
    }
  } finally {
    client.close(force: true);
  }
}
