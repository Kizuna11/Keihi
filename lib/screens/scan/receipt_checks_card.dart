// UC07: compact card on the review screen listing number warnings, with a one-tap pick when AI and OCR disagree.
import 'package:flutter/material.dart';
import '../../models/currency.dart';
import '../../services/receipt_validator.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';

/// Shows [warnings] from validateReceipt. Nothing when the numbers add up. Never blocks saving.
class ReceiptChecksCard extends StatelessWidget {
  final List<ReceiptWarning> warnings;
  final double? currentTotal; // what the Total field says now, to highlight the picked value
  final ValueChanged<double> onPickTotal;
  final String currency; // the receipt's currency: the totals to pick from are in it
  const ReceiptChecksCard(
      {super.key,
      required this.warnings,
      required this.currentTotal,
      required this.onPickTotal,
      this.currency = kHomeCurrency});

  @override
  Widget build(BuildContext context) {
    if (warnings.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final hasError = warnings.any((w) => w.severity == WarningSeverity.error);
    final fg = hasError ? cs.onErrorContainer : cs.onTertiaryContainer;
    return Container(
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(
        color: hasError ? cs.errorContainer : cs.tertiaryContainer,
        borderRadius: Radii.small,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.rule, size: 18, color: fg),
          const SizedBox(width: 8),
          Text('Check the numbers', style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
        ]),
        for (final w in warnings) ...[
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(w.severity == WarningSeverity.error ? Icons.error_outline : Icons.warning_amber,
                size: 16, color: fg),
            const SizedBox(width: 6),
            Expanded(child: Text(w.message, style: TextStyle(color: fg, fontSize: 13))),
          ]),
          if (w.kind == WarningKind.ocrDisagrees) _TotalPicker(warning: w, current: currentTotal, currency: currency, onPick: onPickTotal),
        ],
        const SizedBox(height: 6),
        Text('You can still save. Fix the total or items if they are wrong.',
            style: TextStyle(color: fg.withValues(alpha: 0.8), fontSize: 12)),
      ]),
    );
  }
}

/// Two chips: the AI's total and the total row OCR found. Tapping one puts it in the Total field.
class _TotalPicker extends StatelessWidget {
  final ReceiptWarning warning;
  final double? current;
  final ValueChanged<double> onPick;
  final String currency;
  const _TotalPicker({required this.warning, required this.current, required this.currency, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final options = [('AI', warning.aiTotal!), ('Total row', warning.ocrTotal!)];
    return Padding(
      padding: const EdgeInsets.only(left: 22, top: 6),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final (label, value) in options)
          ChoiceChip(
            label: Text('$label: ${isForeign(currency) ? formatOriginal(currency, value) : formatMoney(value)}'),
            selected: current != null && (current! - value).abs() < 0.005,
            onSelected: (_) => onPick(value),
          ),
      ]),
    );
  }
}
