// A saved transaction drawn as a paper receipt: torn zigzag edges, dashed separators, dotted leaders, a bold total and a decorative barcode.
import 'package:flutter/material.dart';
import '../models/currency.dart';
import '../models/txn.dart';
import '../services/fx_service.dart';
import '../theme/keihi_theme.dart';
import '../utils/format.dart';
import 'amount_text.dart';
import 'category_style.dart';

/// The paper look of [txn] (display only: edits happen in the form below it). Long store names wrap, any number of
/// items is listed, and other currencies show the receipt's own prices with the RM total.
class ReceiptPaper extends StatelessWidget {
  final Txn txn;
  const ReceiptPaper(this.txn, {super.key});

  /// Paper is a touch lighter than the page: white on off-white, a raised grey in dark mode.
  static Color paperOf(ColorScheme cs) =>
      cs.brightness == Brightness.light ? cs.surfaceContainerLowest : cs.surfaceContainerHigh;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final t = txn;
    final muted = tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant);
    String price(double v) => t.isForeign ? formatOriginal(t.currency, v) : formatMoney(v);
    return PhysicalShape(
      clipper: const ZigzagClipper(),
      color: paperOf(cs),
      elevation: 3,
      shadowColor: Shadows.floating(cs.brightness).first.color,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.l + ZigzagClipper.tooth, Space.l, Space.l + ZigzagClipper.tooth),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(storeLabel(t.store),
              textAlign: TextAlign.center, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
          const SizedBox(height: Space.xs),
          Text(formatDay(t.date), textAlign: TextAlign.center, style: muted),
          const SizedBox(height: Space.s),
          Wrap(alignment: WrapAlignment.center, spacing: Space.m, runSpacing: Space.xs, children: [
            _Meta(icon: CategoryIcon(t.category), text: t.category),
            if (t.payment.isNotEmpty) _Meta(icon: Icon(paymentIcon(t.payment), size: 18, color: cs.onSurfaceVariant), text: t.payment),
          ]),
          const DashedLine(),
          if (t.items.isEmpty)
            Text('No items listed', textAlign: TextAlign.center, style: muted)
          else
            for (final i in t.items) _ItemLine(item: i, price: price(i.price), fullPrice: i.discount > 0 ? price(i.fullPrice) : null),
          const DashedLine(),
          if ((t.serviceCharge ?? 0) > 0) _Line('Service charge', price(t.serviceCharge!), style: muted),
          if ((t.discount ?? 0) > 0) _Line('Discount', '-${price(t.discount!)}', style: muted),
          // The bold total line, always in RM.
          Semantics(
            container: true,
            label: 'Total ${formatMoney(t.amount)}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Row(children: [
                Expanded(child: Text('TOTAL', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1))),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: AmountText(t.amount, style: tt.headlineSmall, weight: FontWeight.w800),
                  ),
                ),
              ]),
            ),
          ),
          if (t.isForeign)
            Text(
                'Paid ${formatOriginal(t.currency, t.originalAmount!)}'
                '${t.fxRate != null ? ' at ${formatRate(t.fxRate!)}' : ''}'
                '${t.fxRate != null && t.fxRateSource.isNotEmpty ? ' (${rateSourceLabel(t.fxRateSource, t.fxRateDate)})' : ''}',
                textAlign: TextAlign.end,
                style: money(muted)),
          if (t.reliefTotal > 0)
            Text('Tax relief items: ${formatMoney(t.reliefTotal)}', textAlign: TextAlign.end, style: money(muted)),
          if (t.warrantyUntil case final w?) ...[
            const SizedBox(height: Space.s),
            Row(children: [
              Icon(Icons.verified_user_outlined, size: 18, color: cs.onSurfaceVariant),
              const SizedBox(width: Space.s),
              Expanded(child: Text('Warranty or return until ${formatDay(w)}', style: muted)),
            ]),
          ],
          if (t.note.isNotEmpty) ...[
            const SizedBox(height: Space.s),
            Text(t.note, style: muted?.copyWith(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: Space.m),
          Barcode(seed: t.id ?? '${t.store}${t.date}${t.amount}'),
          const SizedBox(height: Space.xs),
          Text('Thank you', textAlign: TextAlign.center, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 2)),
        ]),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final Widget icon;
  final String text;
  const _Meta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        ExcludeSemantics(child: icon),
        const SizedBox(width: Space.xs),
        Flexible(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ]);
}

/// One item: "2 × Name ........ RM 9.90", the crossed-out full price above a discounted one, and its tax relief tag.
class _ItemLine extends StatelessWidget {
  final TxnItem item;
  final String price;
  final String? fullPrice;
  const _ItemLine({required this.item, required this.price, this.fullPrice});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final name = '${item.qty != 1 ? '${formatQuantity(item.qty)} × ' : ''}${item.name.isEmpty ? 'Item' : item.name}';
    return Semantics(
      container: true,
      label: '$name, $price${item.relief.isNotEmpty ? ', tax relief ${item.relief}' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Flexible(flex: 3, child: Text(name, style: tt.bodyMedium)),
            const Expanded(child: DottedLeader()),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (fullPrice case final f?)
                Text(f,
                    style: money(tt.labelSmall)?.copyWith(color: cs.onSurfaceVariant, decoration: TextDecoration.lineThrough)),
              Text(price, style: AmountText.styleOf(tt.bodyMedium, weight: FontWeight.w600)),
            ]),
          ]),
          if (item.relief.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(children: [
                Icon(reliefIcon(item.relief), size: 14, color: cs.onSurfaceVariant),
                const SizedBox(width: Space.xs),
                Flexible(child: Text('Tax relief: ${item.relief}', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant))),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label, value;
  final TextStyle? style;
  const _Line(this.label, this.value, {this.style});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: money(style)),
        ]),
      );
}

/// Torn paper: small triangle teeth along the top and bottom edges.
class ZigzagClipper extends CustomClipper<Path> {
  const ZigzagClipper();
  static const tooth = 8.0; // height (and half width) of a tooth

  @override
  Path getClip(Size size) {
    final n = (size.width / (tooth * 2)).floor().clamp(1, 1000);
    final w = size.width / n;
    final p = Path()..moveTo(0, tooth);
    for (var i = 0; i < n; i++) {
      p
        ..lineTo(i * w + w / 2, 0)
        ..lineTo((i + 1) * w, tooth);
    }
    p.lineTo(size.width, size.height - tooth);
    for (var i = n; i > 0; i--) {
      p
        ..lineTo(i * w - w / 2, size.height)
        ..lineTo((i - 1) * w, size.height - tooth);
    }
    return p..close();
  }

  @override
  bool shouldReclip(ZigzagClipper oldClipper) => false;
}

/// A dashed separator line across the paper (decoration only).
class DashedLine extends StatelessWidget {
  const DashedLine({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.m),
          child: CustomPaint(
              size: const Size(double.infinity, 1), painter: _DashPainter(Theme.of(context).colorScheme.outline, dash: 6, gap: 4)),
        ),
      );
}

/// Dots from an item's name to its price (decoration only).
class DottedLeader extends StatelessWidget {
  const DottedLeader({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.xs, 0, Space.xs, 5),
          child: CustomPaint(
              size: const Size(double.infinity, 1.5),
              painter: _DashPainter(Theme.of(context).colorScheme.outlineVariant, dash: 1.5, gap: 3, round: true)),
        ),
      );
}

class _DashPainter extends CustomPainter {
  final Color color;
  final double dash, gap;
  final bool round;
  _DashPainter(this.color, {required this.dash, required this.gap, this.round = false});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = round ? StrokeCap.round : StrokeCap.butt;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset((x + dash).clamp(0, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color || old.dash != dash || old.gap != gap;
}

/// A small decorative barcode, the same for the same [seed] (the receipt id). Not a real code; excluded from semantics.
class Barcode extends StatelessWidget {
  final String seed;
  const Barcode({super.key, required this.seed});

  /// Bar widths (1 to 3 units, alternating bar and gap), derived from [seed].
  static List<int> widths(String seed, {int count = 48}) {
    var h = 0x811C9DC5;
    final out = <int>[];
    for (var i = 0; i < count; i++) {
      final c = seed.isEmpty ? i : seed.codeUnitAt(i % seed.length);
      h = ((h ^ (c + i)) * 0x01000193) & 0xFFFFFFFF;
      out.add(1 + (h >> 7) % 3);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Center(
          child: SizedBox(
            width: 180,
            height: 36,
            child: CustomPaint(painter: _BarcodePainter(widths(seed), Theme.of(context).colorScheme.onSurface)),
          ),
        ),
      );
}

class _BarcodePainter extends CustomPainter {
  final List<int> widths;
  final Color color;
  _BarcodePainter(this.widths, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final total = widths.fold<int>(0, (a, w) => a + w);
    final unit = size.width / total;
    final paint = Paint()..color = color;
    var x = 0.0;
    for (var i = 0; i < widths.length; i++) {
      final w = widths[i] * unit;
      if (i.isEven) canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      x += w;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.color != color || old.widths != widths;
}
