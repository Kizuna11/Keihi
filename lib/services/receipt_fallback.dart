// Offline receipt reading with regular expressions, used when Gemini fails (UC06 exception flow).
import '../models/parsed_receipt.dart';

/// Money amounts with exactly two decimals, e.g. "23.40" or "1,234.50".
final _amountRe = RegExp(r'(\d{1,3}(?:,\d{3})+|\d+)\s?[.,]\s?(\d{2})(?!\d)');

List<double> amountsIn(String s) => [
      for (final m in _amountRe.allMatches(s)) double.parse('${m.group(1)!.replaceAll(',', '')}.${m.group(2)}')
    ];

final _finalTotal = RegExp(
    r'grand\s*total|net+\s*total|total\s*payable|amount\s*due|total\s*due|jumlah|rounded\s*total',
    caseSensitive: false);
final _anyTotal = RegExp(r'total', caseSensitive: false);
final _notTotal = RegExp(
    r'sub\s*-?\s*total|total\s*(qty|quantity|item|items|saving|savings|disc|discount|excl|before|sst|gst|tax)'
    r'|tender|change|baki|cash|tunai|point',
    caseSensitive: false);

final _receiptWords = RegExp(
    r'total|jumlah|amount|subtotal|cash|tunai|change|baki|receipt|resit|invoice|invois|\bbill\b|\bbil\b|'
    r'\bsst\b|\btax\b|cukai|\bqty\b|paid|payment|\brm\s?\d',
    caseSensitive: false);

/// Without Gemini, a rough check: a receipt has money amounts and some receipt wording.
bool looksLikeReceipt(String ocr) {
  final amounts = amountsIn(ocr).length;
  return amounts >= 1 && (_receiptWords.hasMatch(ocr) || amounts >= 3);
}

/// Without Gemini: the store is the first row and the total is the last amount on the best total row.
/// [aiBusy] is set when every AI model failed, so the review screen can say so.
ParsedReceipt fallbackParse(String ocr, {bool aiBusy = false}) {
  if (!looksLikeReceipt(ocr)) {
    return ParsedReceipt(
        isReceipt: false,
        notReceiptReason: 'No prices or totals were found, so this doesn\'t look like a receipt.',
        aiBusy: aiBusy);
  }
  final rows = ocr.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  double? total;
  String label = '';
  for (final re in [_finalTotal, _anyTotal]) {
    for (final r in rows) {
      if (!re.hasMatch(r) || _notTotal.hasMatch(r)) continue;
      final a = amountsIn(r);
      if (a.isNotEmpty) {
        total = a.last;
        label = r;
        break;
      }
    }
    if (total != null) break;
  }
  return ParsedReceipt(store: rows.isEmpty ? '' : rows.first, total: total, totalLabel: label, aiBusy: aiBusy);
}
