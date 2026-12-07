// Review screen, a receipt in another currency: the original amount, an editable rate (a guess until confirmed) and "Original: USD 12.00, rate 4.45, RM 53.40".
import 'package:flutter/material.dart';
import '../../models/currency.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/sheet.dart';
import 'review_sections.dart';

/// Lets the user pick the receipt's currency (MYR to go back to ringgit). Null when closed.
Future<String?> pickCurrency(BuildContext context, String current) => showKeihiSheet<String>(
      context,
      tall: true,
      builder: (c) => ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
          child: Text('Currency on the receipt', style: Theme.of(c).textTheme.titleLarge),
        ),
        for (final MapEntry(key: code, value: v) in kCurrencies.entries)
          ListTile(
            minTileHeight: 56,
            leading: SizedBox(width: 48, child: Text(code, style: money(Theme.of(c).textTheme.titleSmall))),
            title: Text(v.name),
            trailing: code == current ? Icon(Icons.check, color: Theme.of(c).colorScheme.primary) : null,
            onTap: () => Navigator.pop(c, code),
          ),
      ]),
    );

/// Under the Total on the review screen: "Paid in another currency?" for an RM receipt.
class OtherCurrencyButton extends StatelessWidget {
  final VoidCallback onPressed;
  const OtherCurrencyButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
            onPressed: onPressed, icon: const Icon(Icons.currency_exchange, size: 18), label: const Text('Paid in another currency?')),
      );
}

class CurrencyPanel extends StatelessWidget {
  final String code;
  final TextEditingController original, rate;
  final bool rateConfirmed;
  final VoidCallback onChangeCurrency, onConfirmRate, onChanged;
  final VoidCallback onRateChanged; // typing a rate confirms it
  const CurrencyPanel(
      {super.key,
      required this.code,
      required this.original,
      required this.rate,
      required this.rateConfirmed,
      required this.onChangeCurrency,
      required this.onConfirmRate,
      required this.onChanged,
      required this.onRateChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final o = double.tryParse(original.text.trim());
    final r = double.tryParse(rate.text.trim());
    return ReviewGroup(
      title: 'Currency: ${kCurrencies[code]?.name ?? code}',
      trailing: TextButton(onPressed: onChangeCurrency, child: const Text('Change')),
      children: [
        TextField(
          controller: original,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => onChanged(),
          style: money(tt.bodyLarge),
          decoration: InputDecoration(labelText: 'Amount on the receipt', prefixText: '$code '),
        ),
        const SizedBox(height: Space.m),
        TextField(
          controller: rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => onRateChanged(),
          style: money(tt.bodyLarge),
          decoration: InputDecoration(labelText: 'Rate: 1 $code in RM', prefixText: 'RM '),
        ),
        const SizedBox(height: Space.m),
        if (o != null && r != null && r > 0)
          Text(currencyLine(code, o, r), style: money(tt.bodyMedium)?.copyWith(color: cs.onSurfaceVariant)),
        if (!rateConfirmed) ...[
          const SizedBox(height: Space.s),
          Container(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.xs, Space.xs),
            decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: Radii.small),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, size: 20, color: cs.onTertiaryContainer),
                const SizedBox(width: Space.s),
                Expanded(
                  child: Text(
                      'This rate is a guess until you confirm it. Check it against your bank or card statement, '
                      'then change it or tap "Rate is right".',
                      style: tt.bodyMedium?.copyWith(color: cs.onTertiaryContainer)),
                ),
              ]),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: onConfirmRate,
                    style: TextButton.styleFrom(foregroundColor: cs.onTertiaryContainer),
                    child: const Text('Rate is right')),
              ),
            ]),
          ),
        ],
      ],
    );
  }
}
