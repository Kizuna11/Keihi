// UC05: Tax relief year summary (from the Tax relief screen and Settings > Data and privacy): each relief's claimed total, cap and remaining, the grand total, and a PDF.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/relief.dart';
import '../../models/txn.dart';
import '../../services/relief_summary.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/large_title.dart';
import '../../widgets/settings_group.dart';
import '../../services/app_lock.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/skeleton.dart';

class YearSummaryPage extends StatefulWidget {
  final int year;
  const YearSummaryPage({super.key, required this.year});

  @override
  State<YearSummaryPage> createState() => _YearSummaryPageState();
}

class _YearSummaryPageState extends State<YearSummaryPage> {
  late int _year = widget.year;
  late Future<ReliefRules> _rules = Repo.loadReliefs(_year);
  final _txns = Repo.txns();
  bool _exporting = false;

  void _pick(int y) => setState(() {
        _year = y;
        _rules = Repo.loadReliefs(y);
      });

  Future<void> _export(ReliefYearSummary s, ReliefRules rules) async {
    setState(() => _exporting = true);
    try {
      final bytes = await reliefSummaryPdf(s, source: rules.source);
      final file = File('${(await getTemporaryDirectory()).path}/keihi-tax-relief-${s.year}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await AppLock.instance.outside(() => SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')], subject: 'Keihi tax relief summary ${s.year}')));
    } catch (_) {
      if (mounted) showSnack(context, "The PDF couldn't be made. Try again.");
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ReliefRules>(
        future: _rules,
        builder: (c, r) => StreamBuilder<List<Txn>>(
          stream: _txns,
          builder: (c, t) {
            if (!r.hasData || !t.hasData) return Scaffold(appBar: AppBar(), body: const ListSkeleton(card: true));
            final s = ReliefYearSummary.of(t.data!, r.data!, _year);
            return YearSummaryView(
              summary: s,
              years: ReliefYearSummary.yearsOf(t.data!, widget.year),
              onYear: _pick,
              exporting: _exporting,
              onExport: () => _export(s, r.data!),
            );
          },
        ),
      );
}

/// The summary for one year; read-only.
class YearSummaryView extends StatelessWidget {
  final ReliefYearSummary summary;
  final List<int> years;
  final ValueChanged<int> onYear;
  final bool exporting;
  final VoidCallback onExport;
  const YearSummaryView(
      {super.key, required this.summary, required this.years, required this.onYear, this.exporting = false, required this.onExport});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final s = summary;
    return LargeTitlePage(
      title: 'Year summary',
      subtitle: 'Tax relief ${s.year} from the receipts you tagged.',
      bottomBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
          child: FilledButton.icon(
            onPressed: exporting ? null : onExport,
            icon: exporting
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Export PDF'),
          ),
        ),
      ),
      children: [
        if (years.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
            child: Row(children: [
              for (final y in years)
                Padding(
                  padding: const EdgeInsets.only(right: Space.s),
                  child: ChoiceChip(label: Text('$y'), selected: y == s.year, onSelected: (_) => onYear(y)),
                ),
            ]),
          ),
        SettingsGroup(padding: const EdgeInsets.all(Space.m), children: [
          Semantics(
            label: 'Total tagged ${formatMoney(s.claimed)}, counted up to each cap ${formatMoney(s.counted)}',
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total tagged', style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AmountText(s.claimed, style: tt.headlineMedium)),
              Text('${formatMoney(s.counted)} counted up to each cap · ${plural(s.itemCount, 'item')}',
                  style: money(tt.bodyMedium)?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
        ]),
        SettingsGroup(label: 'By relief', children: [for (final l in s.lines) _Line(l)]),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.m),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, size: 20, color: cs.onSurfaceVariant),
            const SizedBox(width: Space.s),
            Expanded(child: Text(kReliefGuideNote, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
          ]),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  final ReliefLine line;
  const _Line(this.line);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = line;
    final over = l.cap > 0 && l.claimed > l.cap;
    final detail = l.cap <= 0
        ? '${formatMoney(l.claimed)} tagged'
        : over
            ? '${formatMoney(l.claimed)} of ${formatMoney(l.cap)} · over the cap by ${formatMoney(l.claimed - l.cap)}'
            : '${formatMoney(l.claimed)} of ${formatMoney(l.cap)} · ${formatMoney(l.remaining)} left';
    return Semantics(
      label: '${l.relief.key}: $detail',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(reliefIcon(l.relief.key), color: cs.primary),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.relief.key, style: tt.titleSmall),
              if (l.relief.covers.isNotEmpty)
                Text(l.relief.covers, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: Space.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: l.fraction, minHeight: 6, color: over ? cs.tertiary : cs.primary),
              ),
              const SizedBox(height: Space.xs),
              Text(detail, style: money(tt.bodySmall)?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }
}
