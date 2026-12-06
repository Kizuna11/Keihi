// Sheet to add or edit one receipt line item, including its tax relief tag (part of UC07).
import 'package:flutter/material.dart';
import '../../models/relief.dart';
import '../../models/txn.dart';
import '../../utils/format.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/category_style.dart';
import '../../widgets/sheet.dart';

/// Shows the add ([old] null) or edit item sheet. Returns the new item, or null if cancelled.
Future<TxnItem?> showItemDialog(BuildContext context, TxnItem? old) {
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
              child: TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Paid (after discount)', prefixText: 'RM '))),
        ]),
        const SizedBox(height: Space.m),
        TextField(
            controller: discount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Discount on this item', prefixText: 'RM ', hintText: '0.00')),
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

/// The loaded reliefs, plus the item's current one if the loaded list no longer has it (the dropdown needs
/// its starting value among the options).
List<Relief> _reliefOptions(String current) {
  final loaded = ReliefRules.current.reliefs;
  final old = current.isEmpty || loaded.any((r) => r.key == current) ? null : reliefOf(current);
  return [...loaded, ?old];
}
