// Review screen, a receipt in another currency: the original amount, an editable rate fetched for the receipt date (with its source and date), "Original: USD 12.00, rate 4.45, RM 53.40" and a note about card margins.
import 'package:flutter/material.dart';
import '../../models/currency.dart';
import '../../services/fx_service.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/motion.dart';
import '../../widgets/skeleton.dart';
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

/// A receipt in another currency: the amount on it, the rate (fetched, or typed) with where it came from, the line
/// "Original: USD 12.00, rate 4.42, RM 53.04" and a note about card margins.
class CurrencyPanel extends StatelessWidget {
  final String code;
  final TextEditingController original, rate;

  /// Where the rate came from ([FxService.bnm], [FxService.blended], [FxService.typed], or '' for an older saved one)
  /// and the day it applies to.
  final String source;
  final DateTime? rateDate;
  final bool loading; // a rate is being fetched: a skeleton chip
  final bool missing; // none could be fetched or found on the phone
  final bool filledLastTyped; // ...so the rate typed last time for this currency was filled in
  final VoidCallback onChangeCurrency, onRetry, onChanged, onRateChanged;
  const CurrencyPanel(
      {super.key,
      required this.code,
      required this.original,
      required this.rate,
      this.source = '',
      this.rateDate,
      this.loading = false,
      this.missing = false,
      this.filledLastTyped = false,
      required this.onChangeCurrency,
      required this.onRetry,
      required this.onChanged,
      required this.onRateChanged});

  static const marginNote = 'Card and e-wallet charges add the bank\'s margin. For tax claims, enter the RM amount '
      'that was actually charged.';

  /// "BNM, 7 Dec 2026", "Market rate, 7 Dec 2026", "Rate you entered", "Saved rate".
  static String sourceLabel(String source, DateTime? date) => switch (source) {
        FxService.bnm || FxService.blended =>
          '${source == FxService.bnm ? 'BNM' : 'Market rate'}${date != null ? ', ${formatDay(date)}' : ''}',
        FxService.typed => 'Rate you entered',
        _ => 'Saved rate',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final o = double.tryParse(original.text.trim());
    final r = double.tryParse(rate.text.trim());
    final hasRate = r != null && r > 0;
    final muted = tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant);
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
        const SizedBox(height: Space.s),
        FadeSwitcher(
          child: loading
              ? const _RateChipSkeleton(key: ValueKey('loading'))
              : missing
                  ? _NoRate(key: const ValueKey('missing'), filledLastTyped: filledLastTyped, onRetry: onRetry)
                  : hasRate
                      ? Align(
                          key: ValueKey('rate-$source'),
                          alignment: Alignment.centerLeft,
                          child: _RateChip(sourceLabel(source, rateDate), typed: source == FxService.typed))
                      : const SizedBox.shrink(key: ValueKey('none')),
        ),
        if (o != null && hasRate) ...[
          const SizedBox(height: Space.s),
          Text(currencyLine(code, o, r), style: money(tt.bodyMedium)?.copyWith(color: cs.onSurfaceVariant)),
        ],
        const SizedBox(height: Space.s),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.credit_card, size: 18, color: cs.onSurfaceVariant),
          const SizedBox(width: Space.s),
          Expanded(child: Text(marginNote, style: muted)),
        ]),
      ],
    );
  }
}

/// Where the rate came from, as a small pill.
class _RateChip extends StatelessWidget {
  final String label;
  final bool typed;
  const _RateChip(this.label, {this.typed = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Rate source: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.s + 2, vertical: Space.xs + 2),
        decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(typed ? Icons.edit_outlined : Icons.account_balance_outlined, size: 16, color: cs.onSecondaryContainer),
          const SizedBox(width: Space.xs),
          Flexible(
              child: Text(label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(color: cs.onSecondaryContainer))),
        ]),
      ),
    );
  }
}

/// The chip's shape, shimmering, while the rate is fetched.
class _RateChipSkeleton extends StatelessWidget {
  const _RateChipSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: 'Getting the exchange rate',
        child: Align(
          alignment: Alignment.centerLeft,
          child: Shimmer(
            child: Container(
              width: 150,
              height: 32,
              decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(999)),
            ),
          ),
        ),
      );
}

/// No rate could be fetched (offline, and none on the phone): ask for one; saving works with a typed rate.
class _NoRate extends StatelessWidget {
  final bool filledLastTyped;
  final VoidCallback onRetry;
  const _NoRate({super.key, required this.filledLastTyped, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.xs, Space.xs),
      decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: Radii.small),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.cloud_off_outlined, size: 20, color: cs.onTertiaryContainer),
          const SizedBox(width: Space.s),
          Expanded(
            child: Text(
                filledLastTyped
                    ? 'No rate available. Enter one. The rate you typed last time is filled in.'
                    : 'No rate available. Enter one',
                style: tt.bodyMedium?.copyWith(color: cs.onTertiaryContainer)),
          ),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: cs.onTertiaryContainer),
              child: const Text('Try again')),
        ),
      ]),
    );
  }
}
