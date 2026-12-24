// Building blocks of the Review page (UC07): receipt photo, checks area, AI banner, form groups, category and
// payment pickers, the line item list and its tax relief summary.
import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../models/currency.dart';
import '../../models/txn.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/mascot.dart';
import '../../widgets/amount_text.dart';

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
          borderRadius: Radii.medium,
          child: Stack(children: [
            Image.file(image, height: 140, width: double.infinity, fit: BoxFit.cover),
            const Positioned(
              right: Space.s,
              bottom: Space.s,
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
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(
        color: fromAi ? cs.secondaryContainer : cs.errorContainer,
        borderRadius: Radii.small,
      ),
      child: Row(children: [
        // When the AI could not help, the worried mascot says so at a glance; the text says why.
        if (fromAi) Icon(Icons.auto_awesome, color: fg) else const Mascot(size: 40, expression: MascotExpression.worried),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_message, style: TextStyle(color: fg)),
            const SizedBox(height: Space.xs),
            Text('Source: $source', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg)),
            if (!fromAi && aiError.isNotEmpty)
              Text('Reason: $aiError', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg)),
          ]),
        ),
      ]),
    );
  }
}

/// One titled group of the review form (store and date, payment, category, items, tax relief), on a card.
class ReviewGroup extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;
  const ReviewGroup({super.key, required this.title, this.trailing, required this.children});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: Space.m),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                ?trailing,
              ]),
            ),
            const SizedBox(height: Space.xs),
            ...children,
          ]),
        ),
      );
}

/// The one place for everything to check before saving: notices, the AI banner and feedback, and the number
/// checks. Opens by itself when there is something to look at; the header toggles it.
class ChecksPanel extends StatefulWidget {
  final bool initiallyOpen;
  final String? summary; // e.g. "2 warnings", next to the title
  final List<Widget> children;
  const ChecksPanel({super.key, required this.initiallyOpen, this.summary, required this.children});

  @override
  State<ChecksPanel> createState() => _ChecksPanelState();
}

class _ChecksPanelState extends State<ChecksPanel> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final summary = widget.summary;
    return Card(
      margin: const EdgeInsets.only(bottom: Space.m),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                child: Row(children: [
                  Icon(Icons.fact_check_outlined, color: cs.primary),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Wrap(spacing: Space.s, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text('Checks', style: tt.titleMedium),
                      if (summary != null)
                        Text(summary, style: tt.labelLarge?.copyWith(color: cs.error)),
                    ]),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: Motion.medium,
                    curve: Motion.curve,
                    child: Icon(Icons.expand_more, color: cs.onSurfaceVariant),
                  ),
                ]),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Motion.medium,
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var i = 0; i < widget.children.length; i++) ...[
                      if (i > 0) const SizedBox(height: Space.s),
                      widget.children[i],
                    ],
                  ]),
                ),
        ),
      ]),
    );
  }
}

/// Small note that a value came from the user's past receipts at this store.
class RememberedNote extends StatelessWidget {
  final String text;
  const RememberedNote({super.key, this.text = 'From your past receipts at this store.'});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: Row(children: [
        Icon(Icons.history, size: 16, color: cs.primary),
        const SizedBox(width: Space.s),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.primary))),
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
  Widget build(BuildContext context) => Wrap(spacing: Space.s, runSpacing: Space.s, children: [
        for (final k in categories)
          ChoiceChip(
            avatar: Icon(k == aiCategory ? Icons.auto_awesome : categoryIcon(k),
                size: 18, color: selected == k ? null : categoryColorOf(context, k)),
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
  Widget build(BuildContext context) => Wrap(spacing: Space.s, runSpacing: Space.s, children: [
        for (final k in kPayments)
          ChoiceChip(
            avatar: Icon(paymentIcon(k), size: 18),
            label: Text(k),
            selected: selected == k,
            onSelected: (s) => onChanged(s ? k : ''),
          ),
      ]);
}

/// The receipt's line items with their total. Tap an item to edit it, or × to remove it.
/// Item prices are in the receipt's [currency]; on a foreign receipt they show in RM at [fxRate], the original below.
class ItemList extends StatelessWidget {
  final List<TxnItem> items;
  final ValueChanged<int> onEdit, onRemove;
  final String currency;
  final double? fxRate;
  const ItemList(
      {super.key,
      required this.items,
      required this.onEdit,
      required this.onRemove,
      this.currency = kHomeCurrency,
      this.fxRate});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return Text('No items. Tap Add to list what you bought.', style: TextStyle(color: cs.onSurfaceVariant));
    }
    // The sum of the original prices, converted once (adding rounded RM lines could drift by a sen).
    final itemsTotal = items.fold<double>(0, (a, i) => a + i.price);
    final style = money(Theme.of(context).textTheme.labelMedium)?.copyWith(color: cs.onSurfaceVariant);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++)
        _ItemTile(items[i], currency: currency, fxRate: fxRate, onTap: () => onEdit(i), onRemove: () => onRemove(i)),
      const SizedBox(height: Space.xs),
      Text.rich(
          TextSpan(text: 'Items add up to ${formatItemRm(itemsTotal, currency, fxRate)}', children: [
            if (_showOriginal(currency, fxRate))
              TextSpan(text: ' (${formatOriginal(currency, itemsTotal)})', style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
          style: style,
          textAlign: TextAlign.right),
    ]);
  }
}

/// The original amount is shown as secondary text when the RM one is converted from it.
bool _showOriginal(String currency, double? rate) => isForeign(currency) && rate != null && rate > 0;

/// The tax relief part of the review form: the total of the tagged items and how to change a tag.
/// Shown when the receipt has items.
class ReliefSummary extends StatelessWidget {
  final List<TxnItem> items;
  final bool reliefRemembered; // some relief tags came from the user's past receipts
  final String currency; // the items' currency; shown in RM at [fxRate] when foreign
  final double? fxRate;
  const ReliefSummary(
      {super.key, required this.items, required this.reliefRemembered, this.currency = kHomeCurrency, this.fxRate});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final reliefTotal = items.where((i) => i.relief.isNotEmpty).fold<double>(0, (a, i) => a + i.price);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (reliefTotal > 0)
        Text.rich(
            TextSpan(text: 'Tax relief items: ${formatItemRm(reliefTotal, currency, fxRate)}', children: [
              if (_showOriginal(currency, fxRate))
                TextSpan(
                    text: ' (${formatOriginal(currency, reliefTotal)})',
                    style: money(tt.labelMedium)?.copyWith(color: cs.onSurfaceVariant)),
            ]),
            style: money(tt.titleSmall)?.copyWith(color: cs.primary)),
      if (reliefRemembered)
        Text('Some tax relief tags are from your past receipts at this store.',
            style: tt.bodyMedium?.copyWith(color: cs.primary)),
      Text('Tap an item to change its tax relief.', style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
    ]);
  }
}

class _ItemTile extends StatelessWidget {
  final TxnItem item;
  final VoidCallback onTap, onRemove;
  final String currency;
  final double? fxRate;
  const _ItemTile(this.item,
      {required this.onTap, required this.onRemove, this.currency = kHomeCurrency, this.fxRate});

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
                Text('Discount -${formatItemRm(item.discount, currency, fxRate)}',
                    style: money(Theme.of(context).textTheme.labelMedium)?.copyWith(color: cs.tertiary)),
              if (item.relief.isNotEmpty) _reliefRow(cs),
            ]),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        // A list tile's trailing part is at most 48 dp tall; three lines (a discounted foreign item) shrink to fit.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (item.discount > 0)
            Text(formatItemRm(item.fullPrice, currency, fxRate),
                style: AmountText.styleOf(
                    Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: cs.onSurfaceVariant, decoration: TextDecoration.lineThrough),
                    weight: FontWeight.w500)), // the crossed-out price stays light
          Text(formatItemRm(item.price, currency, fxRate),
              style: AmountText.styleOf(Theme.of(context).textTheme.bodyMedium)),
          // The price as on the receipt, under its RM value.
          if (_showOriginal(currency, fxRate))
            Text(formatOriginal(currency, item.price),
                style: money(Theme.of(context).textTheme.labelSmall)?.copyWith(color: cs.onSurfaceVariant)),
          ]),
        ),
        IconButton(icon: const Icon(Icons.close, size: 18), tooltip: 'Remove', onPressed: onRemove),
      ]),
    );
  }

  /// The item's tax relief tag and how it was decided.
  Widget _reliefRow(ColorScheme cs) => Row(children: [
              Icon(reliefIcon(item.relief), size: 14, color: cs.primary),
              const SizedBox(width: Space.xs),
              Flexible(
                child: Text('Tax relief: ${item.relief}',
                    style: TextStyle(color: cs.primary, fontSize: 12), overflow: TextOverflow.ellipsis),
              ),
              if (reliefSourceLabel(item.reliefSource) case final label?) ...[
                const SizedBox(width: Space.s),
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
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: cs.onSurfaceVariant),
        borderRadius: Radii.small,
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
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
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.s, Space.s),
      decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: Radii.small),
      child: Row(children: [
        Icon(Icons.flag, color: cs.onTertiaryContainer),
        const SizedBox(width: Space.m),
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
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: Radii.small),
      child: Row(children: [
        Icon(icon, color: cs.primary),
        const SizedBox(width: Space.m),
        Expanded(child: Text(text)),
      ]),
    );
  }
}

/// "Warranty or return until": quick chips counted from the receipt date, or a custom date, and Clear.
class WarrantyPicker extends StatelessWidget {
  final DateTime purchased;
  final DateTime? until;
  final ValueChanged<DateTime?> onChanged;
  const WarrantyPicker({super.key, required this.purchased, required this.until, required this.onChanged});

  /// The quick choices: label and the end date they give for [from].
  static List<(String, DateTime)> choicesFor(DateTime from) => [
        ('7 days', DateTime(from.year, from.month, from.day + 7)),
        ('30 days', DateTime(from.year, from.month, from.day + 30)),
        ('1 year', DateTime(from.year + 1, from.month, from.day)),
        ('2 years', DateTime(from.year + 2, from.month, from.day)),
      ];

  Future<void> _custom(BuildContext context) async {
    final first = DateTime(purchased.year, purchased.month, purchased.day);
    final d = await showDatePicker(
        context: context,
        initialDate: until != null && !until!.isBefore(first) ? until! : DateTime(first.year + 1, first.month, first.day),
        firstDate: first,
        lastDate: DateTime(first.year + 10, 12, 31),
        helpText: 'Warranty or return until');
    if (d != null) onChanged(d);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final choices = choicesFor(purchased);
    bool same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final quick = until != null && choices.any((c) => same(c.$2, until!));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          until == null
              ? 'Optional. Keihi reminds you 7 days before it ends.'
              : 'Until ${formatDay(until!)}. Keihi reminds you 7 days before.',
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: Space.s),
      Wrap(spacing: Space.s, runSpacing: Space.s, children: [
        for (final (label, date) in choices)
          ChoiceChip(
            label: Text(label),
            selected: until != null && same(until!, date),
            onSelected: (_) => onChanged(date),
          ),
        ChoiceChip(
          avatar: const Icon(Icons.event_outlined, size: 18),
          label: Text(until != null && !quick ? formatDay(until!) : 'Custom'),
          selected: until != null && !quick,
          onSelected: (_) => _custom(context),
        ),
        if (until != null)
          ActionChip(avatar: const Icon(Icons.close, size: 18), label: const Text('Clear'), onPressed: () => onChanged(null)),
      ]),
    ]);
  }
}
