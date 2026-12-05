// Dialog to add or edit one receipt line item, including its tax relief tag (part of UC07).
import 'package:flutter/material.dart';
import '../../models/relief.dart';
import '../../models/txn.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';

/// Shows the add ([old] null) or edit item dialog. Returns the new item, or null if cancelled.
Future<TxnItem?> showItemDialog(BuildContext context, TxnItem? old) {
  final name = TextEditingController(text: old?.name ?? '');
  final qty = TextEditingController(text: old == null ? '1' : formatQuantity(old.qty));
  final price = TextEditingController(text: formatAmountInput(old?.price));
  var relief = old?.relief ?? '';
  return showDialog<TxnItem>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(old == null ? 'Add item' : 'Edit item'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Item')),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: qty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qty'))),
          const SizedBox(width: 12),
          Expanded(
              flex: 2,
              child: TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Line total', prefixText: 'RM '))),
        ]),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: relief,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Tax relief ($kReliefYear)'),
          items: [
            const DropdownMenuItem(value: '', child: Text('None')),
            for (final r in kReliefs)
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
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(
            onPressed: () {
              final p = double.tryParse(price.text.trim());
              if (name.text.trim().isEmpty || p == null) return;
              Navigator.pop(
                  c,
                  TxnItem(
                      name: name.text.trim(), qty: double.tryParse(qty.text.trim()) ?? 1, price: p, relief: relief));
            },
            child: const Text('OK')),
      ],
    ),
  );
}
