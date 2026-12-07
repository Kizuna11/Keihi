// UC05 (tax relief): the year summary (claimed, cap and remaining per relief, from tagged items) and its PDF. Read-only: tagging is unchanged.
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/currency.dart';
import 'fx_service.dart';
import '../models/relief.dart';
import '../models/txn.dart';
import '../utils/format.dart';
import '../widgets/relief_card.dart' show reliefItemsByKey;

/// The note shown on the screen and printed in the PDF.
const kReliefGuideNote = 'This is a guide from the receipts you tagged in Keihi, not tax advice. Check the LHDN rules '
    'for your year of assessment, and keep your receipts.';

/// One relief in the summary: the tagged items behind it and the yearly cap.
class ReliefLine {
  final Relief relief;
  final List<(Txn, TxnItem)> items; // newest first
  const ReliefLine(this.relief, this.items);

  double get claimed => items.fold(0, (a, p) => a + p.$1.rmOf(p.$2));
  double get cap => relief.limit;

  /// What counts towards the relief: the claimed amount, up to the cap.
  double get counted => cap > 0 && claimed > cap ? cap : claimed;
  double get remaining => cap > claimed ? cap - claimed : 0;
  double get fraction => cap <= 0 ? (claimed > 0 ? 1 : 0) : (claimed / cap).clamp(0, 1).toDouble();
}

/// Every relief of [rules] for [year] (tagged or not, in the rules' order), plus tags whose key is not in the rules
/// any more (so nothing tagged goes missing), and the totals.
class ReliefYearSummary {
  final int year;
  final List<ReliefLine> lines;
  const ReliefYearSummary(this.year, this.lines);

  factory ReliefYearSummary.of(List<Txn> all, ReliefRules rules, int year) {
    final byKey = reliefItemsByKey(all, year);
    for (final list in byKey.values) {
      list.sort((a, b) => b.$1.date.compareTo(a.$1.date));
    }
    final known = {for (final r in rules.reliefs) r.key};
    return ReliefYearSummary(year, [
      for (final r in rules.reliefs) ReliefLine(r, byKey[r.key] ?? const []),
      for (final e in byKey.entries)
        if (!known.contains(e.key)) ReliefLine(reliefOf(e.key) ?? Relief(e.key, 0, ''), e.value),
    ]);
  }

  double get claimed => lines.fold(0, (a, l) => a + l.claimed);
  double get counted => lines.fold(0, (a, l) => a + l.counted);
  int get itemCount => lines.fold(0, (a, l) => a + l.items.length);

  /// The years to offer: [current] and every year with a receipt, newest first.
  static List<int> yearsOf(List<Txn> all, int current) =>
      ({current, for (final t in all) t.date.year}.toList()..sort((a, b) => b.compareTo(a)));
}

/// The summary as a PDF: the note, a table of reliefs, then the receipts behind each relief.
/// The PDF's "Paid in" cell: "RM", or "USD 12.00 at 4.45" (currency, original amount and rate), with the rate's
/// date and source when known: "USD 12.00 at 4.42 (BNM, 7 Dec 2026)".
String paidInText(Txn t, TxnItem i) {
  if (!t.isForeign || t.fxRate == null) return 'RM';
  final known = t.fxRateDate != null || t.fxRateSource.isNotEmpty;
  return '${formatOriginal(t.currency, i.price)} at ${formatRate(t.fxRate!)}'
      '${known ? ' (${rateSourceLabel(t.fxRateSource, t.fxRateDate)})' : ''}';
}

Future<Uint8List> reliefSummaryPdf(ReliefYearSummary s, {String source = ''}) async {
  pw.Font? regular, bold;
  try {
    regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Figtree-Regular.ttf'));
    bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Figtree-Bold.ttf'));
  } catch (_) {} // tests, or a missing asset: the PDF's built-in font
  final doc = pw.Document(
      title: 'Keihi tax relief summary ${s.year}',
      creator: 'Keihi',
      theme: regular == null ? null : pw.ThemeData.withFont(base: regular, bold: bold));
  const head = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  final grey = PdfColor.fromInt(0xFF6B6660);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Page ${c.pageNumber} of ${c.pagesCount}', style: pw.TextStyle(color: grey, fontSize: 9))),
    build: (c) => [
      pw.Text('Tax relief summary ${s.year}', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      if (source.isNotEmpty) pw.Text('Rules: $source', style: pw.TextStyle(color: grey)),
      pw.SizedBox(height: 8),
      pw.Text(kReliefGuideNote, style: pw.TextStyle(color: grey, fontSize: 10)),
      pw.SizedBox(height: 16),
      pw.TableHelper.fromTextArray(
        headers: ['Relief', 'Claimed', 'Cap', 'Remaining'],
        headerStyle: head,
        cellAlignments: {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight, 3: pw.Alignment.centerRight},
        data: [
          for (final l in s.lines)
            [l.relief.key, formatMoney(l.claimed), l.cap > 0 ? formatMoney(l.cap) : '-', l.cap > 0 ? formatMoney(l.remaining) : '-'],
          ['Total', formatMoney(s.claimed), '', ''],
        ],
      ),
      pw.SizedBox(height: 6),
      pw.Text('Counted up to each cap: ${formatMoney(s.counted)}', style: head),
      for (final l in s.lines)
        if (l.items.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.Text('${l.relief.key} (${plural(l.items.length, 'item')})', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            // Paid in another currency: the item's amount in it and the rate (the RM amount is what counts).
            headers: ['Date', 'Merchant', 'Item', 'Amount', 'Paid in'],
            headerStyle: head,
            cellAlignments: {3: pw.Alignment.centerRight},
            data: [
              for (final (t, i) in l.items)
                [formatDay(t.date), storeLabel(t.store), i.name, formatMoney(t.rmOf(i)), paidInText(t, i)],
            ],
          ),
        ],
    ],
  ));
  return doc.save();
}
