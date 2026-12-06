// Building blocks of the Review page (UC07): receipt photo, AI banner, headings, category and payment
// pickers, and the line item list.
import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../models/txn.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';

/// Thumbnail of the scanned receipt; tap to open it full screen with zoom.
class ReceiptPhoto extends StatelessWidget {
  final File image;
  const ReceiptPhoto(this.image, {super.key});

  void _view(BuildContext context) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: InteractiveViewer(child: Image.file(image)),
        ),
      );

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => _view(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(children: [
            Image.file(image, height: 160, width: double.infinity, fit: BoxFit.cover),
            const Positioned(
              right: 8,
              bottom: 8,
              child: Chip(
                  avatar: Icon(Icons.zoom_in, size: 18),
                  label: Text('Tap to view'),
                  visualDensity: VisualDensity.compact),
            ),
          ]),
        ),
      );
}

/// "Filled in by AI" notice, or a warning when every AI model failed and the offline fallback was used.
/// The second line names the source: the model that answered, or "fallback".
class AiBanner extends StatelessWidget {
  final bool fromAi;
  final String source; // ParsedReceipt.source
  final bool aiBusy; // every model was busy (quota, overload, timeout, bad reply)
  final String aiError; // why the AI failed (ParsedReceipt.aiError), shown under the message
  const AiBanner({super.key, required this.fromAi, this.source = 'fallback', this.aiBusy = false, this.aiError = ''});

  String get _message {
    if (fromAi) return 'Filled in by AI. Please check the details before saving.';
    if (aiBusy) return 'AI is busy, please try again or edit manually.';
    return 'AI couldn\'t read this receipt, so some details may be missing. Please fill them in.';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = fromAi ? cs.onSecondaryContainer : cs.onErrorContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fromAi ? cs.secondaryContainer : cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(fromAi ? Icons.auto_awesome : Icons.warning_amber, color: fg),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_message, style: TextStyle(color: fg)),
            const SizedBox(height: 2),
            Text('Source: $source', style: TextStyle(color: fg.withValues(alpha: 0.8), fontSize: 12)),
            if (!fromAi && aiError.isNotEmpty)
              Text('Reason: $aiError', style: TextStyle(color: fg.withValues(alpha: 0.8), fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

/// Title above each part of the form, with an optional button on the right.
class FormHeading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const FormHeading(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleSmall)),
          ?trailing,
        ]),
      );
}

/// Small note that a value came from the user's past receipts at this store.
class RememberedNote extends StatelessWidget {
  final String text;
  const RememberedNote({super.key, this.text = 'From your past receipts at this store.'});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(Icons.history, size: 16, color: cs.primary),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: TextStyle(color: cs.primary, fontSize: 13))),
      ]),
    );
  }
}

/// One chip per category plus a "New" chip. [aiCategory] (a new category Gemini suggested) gets a sparkle icon.
class CategoryPicker extends StatelessWidget {
  final List<String> categories;
  final String selected;
  final String? aiCategory;
  final ValueChanged<String> onSelected;
  final VoidCallback onNew;
  const CategoryPicker(
      {super.key,
      required this.categories,
      required this.selected,
      required this.aiCategory,
      required this.onSelected,
      required this.onNew});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in categories)
          ChoiceChip(
            avatar: Icon(k == aiCategory ? Icons.auto_awesome : categoryIcon(k),
                size: 18, color: selected == k ? null : categoryColor(k)),
            label: Text(k),
            selected: selected == k,
            onSelected: (_) => onSelected(k),
          ),
        ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('New'), onPressed: onNew),
      ]);
}

/// One chip per payment method; tapping the selected one clears it ('' = not known).
class PaymentPicker extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  const PaymentPicker({super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in kPayments)
          ChoiceChip(
            avatar: Icon(paymentIcon(k), size: 18),
            label: Text(k),
            selected: selected == k,
            onSelected: (s) => onChanged(s ? k : ''),
          ),
      ]);
}

/// The receipt's line items with their totals. Tap an item to edit it, or × to remove it.
class ItemList extends StatelessWidget {
  final List<TxnItem> items;
  final bool reliefRemembered; // some relief tags came from the user's past receipts
  final ValueChanged<int> onEdit, onRemove;
  const ItemList(
      {super.key, required this.items, required this.reliefRemembered, required this.onEdit, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return Text('No items. Tap Add to list what you bought.', style: TextStyle(color: cs.onSurfaceVariant));
    }
    final itemsTotal = items.fold<double>(0, (a, i) => a + i.price);
    final reliefTotal = items.where((i) => i.relief.isNotEmpty).fold<double>(0, (a, i) => a + i.price);
    final small = TextStyle(color: cs.onSurfaceVariant, fontSize: 12);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++) _ItemTile(items[i], onTap: () => onEdit(i), onRemove: () => onRemove(i)),
      Text('Items add up to ${formatMoney(itemsTotal)}', style: small, textAlign: TextAlign.right),
      if (reliefTotal > 0)
        Text('Tax relief items: ${formatMoney(reliefTotal)}',
            style: TextStyle(color: cs.primary, fontSize: 12, fontWeight: FontWeight.w600), textAlign: TextAlign.right),
      if (reliefRemembered)
        Text('Some tax relief tags are from your past receipts at this store.',
            style: TextStyle(color: cs.primary, fontSize: 12), textAlign: TextAlign.right),
      Text('Tap an item to change its tax relief.', style: small, textAlign: TextAlign.right),
    ]);
  }
}

class _ItemTile extends StatelessWidget {
  final TxnItem item;
  final VoidCallback onTap, onRemove;
  const _ItemTile(this.item, {required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Text('${formatQuantity(item.qty)}×', style: const TextStyle(fontWeight: FontWeight.w600)),
      title: Text(item.name),
      subtitle: item.discount <= 0 && item.relief.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (item.discount > 0)
                Text('Discount -${formatMoney(item.discount)}', style: TextStyle(color: cs.tertiary, fontSize: 12)),
              if (item.relief.isNotEmpty) _reliefRow(cs),
            ]),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (item.discount > 0)
            Text(formatMoney(item.fullPrice),
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, decoration: TextDecoration.lineThrough)),
          Text(formatMoney(item.price)),
        ]),
        IconButton(icon: const Icon(Icons.close, size: 18), tooltip: 'Remove', onPressed: onRemove),
      ]),
    );
  }

  /// The item's tax relief tag and how it was decided.
  Widget _reliefRow(ColorScheme cs) => Row(children: [
              Icon(reliefIcon(item.relief), size: 14, color: cs.primary),
              const SizedBox(width: 4),
              Flexible(
                child: Text('Tax relief: ${item.relief}',
                    style: TextStyle(color: cs.primary, fontSize: 12), overflow: TextOverflow.ellipsis),
              ),
              if (reliefSourceLabel(item.reliefSource) case final label?) ...[
                const SizedBox(width: 6),
                _SourceLabel(label),
              ],
            ]);
}

/// How a tax relief tag was decided, as shown next to it; null for the user's own choice or older data.
String? reliefSourceLabel(String source) => switch (source) {
      'rule' => 'Rule',
      'ai' => 'AI suggested',
      'memory' => 'From your past receipts',
      _ => null,
    };

/// A small outlined label, e.g. "Rule" or "AI suggested".
class _SourceLabel extends StatelessWidget {
  final String text;
  const _SourceLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
    );
  }
}

/// Shown on a saved transaction flagged with "Save and check later", with a "Mark as checked" button.
class NeedsReviewBanner extends StatelessWidget {
  final VoidCallback onMarkChecked;
  const NeedsReviewBanner({super.key, required this.onMarkChecked});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.flag, color: cs.onTertiaryContainer),
        const SizedBox(width: 12),
        Expanded(
            child: Text('You saved this to check later.', style: TextStyle(color: cs.onTertiaryContainer))),
        TextButton(onPressed: onMarkChecked, child: const Text('Mark as checked')),
      ]),
    );
  }
}

/// UC06 (AI feedback): "Is this result correct?" with thumbs up and down. Tapping the chosen one again clears it.
class AiFeedbackRow extends StatelessWidget {
  final String value; // 'good', 'bad' or ''
  final ValueChanged<String> onChanged;
  const AiFeedbackRow({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget thumb(String v, IconData off, IconData on, String tip) => IconButton(
          tooltip: tip,
          isSelected: value == v,
          icon: Icon(off),
          selectedIcon: Icon(on, color: cs.primary),
          onPressed: () => onChanged(value == v ? '' : v),
        );
    return Row(children: [
      Expanded(child: Text('Is this result correct?', style: TextStyle(color: cs.onSurfaceVariant))),
      thumb('good', Icons.thumb_up_outlined, Icons.thumb_up, 'Correct'),
      thumb('bad', Icons.thumb_down_outlined, Icons.thumb_down, 'Not correct'),
    ]);
  }
}

/// A one-line notice at the top of the review screen (e.g. "Read from a PDF file").
class NoticeBanner extends StatelessWidget {
  final String text;
  final IconData icon;
  const NoticeBanner(this.text, {super.key, this.icon = Icons.info_outline});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(icon, color: cs.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ]),
    );
  }
}
