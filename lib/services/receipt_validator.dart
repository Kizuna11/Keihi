// UC07: checks that a receipt's numbers add up (items, subtotal, charges, total) and shows warnings. Plain Dart.
import '../models/currency.dart';
import '../models/parsed_receipt.dart';
import 'receipt_fallback.dart';

/// Malaysian cash totals are rounded to the nearest 5 sen, so a difference up to this is expected.
const kRoundingAllowance = 0.05;

/// Extra room for floating point and 1-sen rounding of tax lines.
const kAmountTolerance = 0.005;

enum WarningSeverity { warning, error }

enum WarningKind {
  totalMissing,
  totalNotPositive,
  itemsVsSubtotal, // the line items don't add up to the printed subtotal
  sumVsTotal, // subtotal (or items) + service charge + tax - discount doesn't match the total
  totalNotInText, // the total isn't printed anywhere in the OCR text
  ocrDisagrees, // the AI's total and the total row OCR found are different; the user picks one
}

class ReceiptWarning {
  final WarningKind kind;
  final WarningSeverity severity;
  final String message;
  final double? aiTotal, ocrTotal; // only for ocrDisagrees
  const ReceiptWarning(this.kind, this.severity, this.message, {this.aiTotal, this.ocrTotal});

  @override
  String toString() => '$kind: $message';
}

String _rm(double v) => 'RM ${v.toStringAsFixed(2)}';
bool _same(double a, double b, {double allowance = 0}) => (a - b).abs() <= allowance + kAmountTolerance;

/// The last amount on the first row matching [label] (and not [exclude]), or null.
double? _rowAmount(String ocr, RegExp label, {RegExp? exclude}) {
  for (final row in ocr.split('\n')) {
    if (!label.hasMatch(row) || (exclude?.hasMatch(row) ?? false)) continue;
    final a = amountsIn(row);
    if (a.isNotEmpty) return a.last;
  }
  return null;
}

/// The printed subtotal ("SUBTOTAL", "SUB-TOTAL", "SUB TOTAL"), or null.
double? ocrSubtotal(String ocr) => _rowAmount(ocr, RegExp(r'sub\s*-?\s*total', caseSensitive: false));

/// The printed tax (SST, GST, service tax, "CUKAI"), or null. Skips rows such as "TOTAL INCL. SST" and the
/// "TAX INVOICE" heading.
double? ocrTax(String ocr) => _rowAmount(ocr, RegExp(r'\b(sst|gst|tax|cukai)\b', caseSensitive: false),
    exclude: RegExp(r'total|incl|excl|before|invoice|invois|charge', caseSensitive: false));

/// The printed service charge ("SERVICE CHARGE 10%", "SVC CHG"), or null.
double? ocrServiceCharge(String ocr) =>
    _rowAmount(ocr, RegExp(r'service\s*charge|svc\.?\s*ch', caseSensitive: false));

/// Checks the receipt's numbers. Warnings never block saving.
/// [ocrText] is the receipt text, used for the subtotal, tax and service charge rows (the AI schema has no
/// subtotal or tax) and to check the total is printed. [aiTotal] is the total the AI first read; when it
/// differs from the total row in [ocrText], the warning carries both so the user can pick one.
List<ReceiptWarning> validateReceipt(ParsedReceipt p,
    {String ocrText = '', double? aiTotal, String currency = kHomeCurrency}) {
  final warnings = <ReceiptWarning>[];
  // The numbers are all in the receipt's own currency, so the messages name it ("JPY 610", not RM).
  String amt(double v) => isForeign(currency) ? formatOriginal(currency, v) : _rm(v);
  final total = p.total;
  final subtotal = ocrSubtotal(ocrText);
  final serviceCharge = p.serviceCharge ?? ocrServiceCharge(ocrText);
  final tax = ocrTax(ocrText);
  final itemsSum = p.items.isEmpty ? null : p.items.fold<double>(0, (a, i) => a + i.price);
  // Some receipts print the subtotal before item discounts, others after, so either sum may match it.
  final itemsFull = p.items.isEmpty ? null : p.items.fold<double>(0, (a, i) => a + i.fullPrice);
  final itemDiscounts = p.items.fold<double>(0, (a, i) => a + i.discount);
  // The receipt's discount includes the item discounts (see the Gemini prompt). When the subtotal is printed after
  // the item discounts, only the rest of the discount still comes off it.
  final subtotalAfterItemDiscounts =
      subtotal != null && itemsSum != null && itemDiscounts > 0 && _same(itemsSum, subtotal);
  double? discount = p.discount ?? (itemDiscounts > 0 ? itemDiscounts : null);
  if (discount != null && subtotalAfterItemDiscounts) {
    discount = discount - itemDiscounts > kAmountTolerance ? discount - itemDiscounts : null;
  }

  if (total == null) {
    warnings.add(const ReceiptWarning(WarningKind.totalMissing, WarningSeverity.error, 'No total was found.'));
  } else if (total <= 0) {
    warnings.add(ReceiptWarning(
        WarningKind.totalNotPositive, WarningSeverity.error, 'The total is ${amt(total)}. It should be more than zero.'));
  }

  if (itemsSum != null && subtotal != null && !_same(itemsSum, subtotal) && !_same(itemsFull!, subtotal)) {
    warnings.add(ReceiptWarning(WarningKind.itemsVsSubtotal, WarningSeverity.warning,
        'Items add up to ${amt(itemsSum)} but the subtotal is ${amt(subtotal)}.'));
  }

  if (total != null && total > 0) {
    final base = subtotal ?? itemsFull;
    if (base != null) {
      final expected = base + (serviceCharge ?? 0) + (tax ?? 0) - (discount ?? 0);
      if (!_same(expected, total, allowance: kRoundingAllowance)) {
        final parts = [
          '${subtotal != null ? 'Subtotal' : 'Items'} ${amt(base)}',
          if (serviceCharge != null) '+ service charge ${amt(serviceCharge)}',
          if (tax != null) '+ tax ${amt(tax)}',
          if (discount != null) '- discount ${amt(discount)}',
        ];
        final message = parts.length == 1
            ? '${subtotal != null ? 'The subtotal is' : 'Items add up to'} ${amt(base)} but the total is ${amt(total)}.'
            : '${parts.join(' ')} = ${amt(expected)}, but the total is ${amt(total)}.';
        warnings.add(ReceiptWarning(WarningKind.sumVsTotal, WarningSeverity.warning, message));
      }
    }

    final ocrTotal = ocrText.isEmpty ? null : fallbackParse(ocrText).total;
    final readByAi = aiTotal ?? (p.fromAi ? total : null);
    if (readByAi != null && ocrTotal != null && !_same(readByAi, ocrTotal)) {
      warnings.add(ReceiptWarning(WarningKind.ocrDisagrees, WarningSeverity.warning,
          'The AI read ${amt(readByAi)} but the receipt\'s total row says ${amt(ocrTotal)}.',
          aiTotal: readByAi, ocrTotal: ocrTotal));
    } else {
      final printed = amountsIn(ocrText);
      if (printed.isNotEmpty && !printed.any((a) => _same(a, total))) {
        warnings.add(ReceiptWarning(WarningKind.totalNotInText, WarningSeverity.warning,
            '${amt(total)} isn\'t printed anywhere on the receipt. Check it against the photo.'));
      }
    }
  }
  return warnings;
}
