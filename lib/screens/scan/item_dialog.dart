// Sheet to add or edit one receipt line item, including its tax relief tag (part of UC07).
import 'package:flutter/material.dart';
import '../../models/currency.dart';
import '../../models/relief.dart';
import '../../models/txn.dart';
import '../../utils/format.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/category_style.dart';
import '../../widgets/sheet.dart';

/// Shows the add ([old] null) or edit item sheet. Returns the new item, or null if cancelled.
/// On a receipt in another [currency] the price is typed in that currency (as stored), with the RM at [rate] below.
Future<TxnItem?> showItemDialog(BuildContext context, TxnItem? old, {String currency = kHomeCurrency, double? rate}) {
  final foreign = isForeign(currency);
  final name = TextEditingController(text: old?.name ?? '');
  final qty = TextEditingController(text: old == null ? '1' : formatQuantity(old.qty));
  final price = TextEditingController(text: formatAmountInput(old?.price));
  final discount = TextEditingController(text: (old?.discount ?? 0) > 0 ? formatAmountInput(old!.discount) : '');
  var relief = old?.relief ?? '';
  return showKeihiSheet<TxnItem>(
    context,
    builder: (c) => SheetBody(
      title: old == null ? 'Add item' : 'Edit item',
      body: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Item')),
        const SizedBox(height: Space.m),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: qty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qty'))),
          const SizedBox(width: Space.m),
          Expanded(
              flex: 2,
              child: !foreign
                  ? TextField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Paid (after discount)', prefixText: 'RM '))
                  : ListenableBuilder(
                      listenable: price,
                      builder: (_, _) => TextField(
                          controller: price,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                              labelText: 'Price ($currency)',
                              helperText: aboutRm(price.text, currency, rate))))),
        ]),
        const SizedBox(height: Space.m),
        TextField(
            controller: discount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: 'Discount on this item', prefixText: foreign ? '$currency ' : 'RM ', hintText: '0.00')),
        const SizedBox(height: Space.m),
        DropdownButtonFormField<String>(
          initialValue: relief,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Tax relief ($kReliefYear)'),
          items: [
            const DropdownMenuItem(value: '', child: Text('None')),
            for (final r in _reliefOptions(old?.relief ?? ''))
              DropdownMenuItem(
                value: r.key,
                child: Row(children: [
                  Icon(reliefIcon(r.key), size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${r.key} (max ${formatMoney(r.limit)})', overflow: TextOverflow.ellipsis)),
                ]),
              ),
          ],
          onChanged: (v) => relief = v ?? '',
        ),
      ]),
      actions: [
        FilledButton(
            onPressed: () {
              final p = double.tryParse(price.text.trim());
              if (name.text.trim().isEmpty || p == null) return;
              confirmSheet(
                  c,
                  TxnItem(
                    name: name.text.trim(),
                    qty: double.tryParse(qty.text.trim()) ?? 1,
                    price: p,
                    discount: (double.tryParse(discount.text.trim()) ?? 0).abs(),
                    relief: relief,
                    // UC07: a tag the user picked or changed is 'manual'; an unchanged tag keeps its source.
                    reliefSource: relief.isEmpty ? '' : (relief == old?.relief ? old!.reliefSource : 'manual'),
                  ));
            },
            child: const Text('OK')),
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
      ],
    ),
  );
}

/// "about RM 15.74": the typed original [text] at [rate]; null for an RM receipt, no rate or no number yet.
String? aboutRm(String text, String currency, double? rate) {
  final v = double.tryParse(text.trim());
  if (!isForeign(currency) || rate == null || rate <= 0 || v == null) return null;
  return 'about ${formatItemRm(v, currency, rate)}';
}

/// The loaded reliefs, plus the item's current one if the loaded list no longer has it (the dropdown needs
/// its starting value among the options).
List<Relief> _reliefOptions(String current) {
  final loaded = ReliefRules.current.reliefs;
  final old = current.isEmpty || loaded.any((r) => r.key == current) ? null : reliefOf(current);
  return [...loaded, ?old];
}
