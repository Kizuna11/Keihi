// Researcher results (the researcher's account only): usability, quick feedback and expert review totals with
// filters by group and About you, the Chapter 4 tables to copy, and every raw row as a CSV to share.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/user_testing.dart';
import '../../models/user_testing_text.dart';
import '../../services/app_lock.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/section_card.dart';
import '../../widgets/skeleton.dart';

Future<List<UtResponse>> _loadAll() async =>
    [for (final r in await Repo.userTestingResponses()) UtResponse(r.data, r.createdAt)];

String _f(double? v, [int d = 1]) => v == null ? '-' : v.toStringAsFixed(d);
String _pct(double? v) => v == null ? '-' : '${v.toStringAsFixed(0)}%';

class ResultsPage extends StatefulWidget {
  final Future<List<UtResponse>> Function() load;
  const ResultsPage({super.key, this.load = _loadAll});

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  late Future<List<UtResponse>> _data = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<UtResponse>>(
        future: _data,
        builder: (c, s) {
          if (s.hasError) {
            return Scaffold(
              appBar: AppBar(title: const Text(UtText.resultsTitle)),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(Space.l),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text(UtText.loadFailed, textAlign: TextAlign.center),
                    const SizedBox(height: Space.m),
                    OutlinedButton(
                        onPressed: () => setState(() {
                              _data = widget.load();
                            }),
                        child: const Text(UtText.retry)),
                  ]),
                ),
              ),
            );
          }
          if (!s.hasData) {
            return Scaffold(appBar: AppBar(title: const Text(UtText.resultsTitle)), body: const ListSkeleton(card: true));
          }
          return ResultsView(responses: s.data!);
        },
      );
}

/// The results for [responses], with the filters.
class ResultsView extends StatefulWidget {
  final List<UtResponse> responses;
  const ResultsView({super.key, required this.responses});

  @override
  State<ResultsView> createState() => _ResultsViewState();
}

class _ResultsViewState extends State<ResultsView> {
  UtFilter _filter = const UtFilter();

  List<UtResponse> get _shown => [for (final r in widget.responses) if (_filter.matches(r)) r];

  Future<void> _shareCsv() async {
    try {
      final file = File('${(await getTemporaryDirectory()).path}/keihi-user-testing.csv');
      await file.writeAsString(buildCsv(_shown), flush: true);
      await AppLock.instance.outside(() => SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')], subject: 'Keihi user testing results')));
    } catch (_) {
      if (mounted) showSnack(context, "The CSV couldn't be made. Try again.");
    }
  }

  Widget _chips(String label, List<(String, String)> options, String? value, UtFilter Function(String?) set) => Padding(
        padding: const EdgeInsets.only(bottom: Space.s),
        child: Wrap(spacing: Space.s, runSpacing: Space.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          ChoiceChip(
              label: const Text(UtText.filterAll),
              selected: value == null,
              onSelected: (_) => setState(() => _filter = set(null))),
          for (final (k, text) in options)
            ChoiceChip(label: Text(text), selected: value == k, onSelected: (_) => setState(() => _filter = set(k))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final f = _filter;
    final shown = _shown;
    final u = UsabilitySummary(shown);
    final heuristicDocs = [for (final r in shown) if (r.type == 'heuristic') r];
    final allIssues = [for (final r in heuristicDocs) ...r.issues];
    final hs = summariseHeuristics(allIssues);
    final quick = [for (final r in shown) if (r.type == 'quick') r];
    return Scaffold(
      appBar: AppBar(title: const Text(UtText.resultsTitle), actions: [
        IconButton(
          tooltip: UtText.chapterTables,
          icon: const Icon(Icons.table_chart_outlined),
          onPressed: () => openPage(context, ChapterTablesPage(usability: u, heuristics: hs)),
        ),
        IconButton(tooltip: UtText.shareCsv, icon: const Icon(Icons.ios_share_outlined), onPressed: _shareCsv),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.xl), children: [
        _chips(UtText.filterGroup, UtText.groups, f.group,
            (v) => UtFilter(group: v, role: f.role, ageGroup: f.ageGroup, watched: f.watched)),
        _chips(UtText.roleLabel, UtText.roles, f.role,
            (v) => UtFilter(group: f.group, role: v, ageGroup: f.ageGroup, watched: f.watched)),
        _chips(UtText.ageLabel, UtText.ages, f.ageGroup,
            (v) => UtFilter(group: f.group, role: f.role, ageGroup: v, watched: f.watched)),
        _chips(UtText.watchedLabel, UtText.watched, f.watched,
            (v) => UtFilter(group: f.group, role: f.role, ageGroup: f.ageGroup, watched: v)),
        const SizedBox(height: Space.s),
        _UsabilityCard(u),
        const SizedBox(height: Space.m),
        _QuickCard(quick),
        const SizedBox(height: Space.m),
        _HeuristicCard(evaluators: {for (final r in heuristicDocs) r.str('participantCode')}.length, hs: hs, all: allIssues),
      ]),
    );
  }
}

/// A label, its value on the right and an optional bar (value / max).
class _Metric extends StatelessWidget {
  final String label, value;
  final double? bar, max;
  final String? note;
  const _Metric(this.label, this.value, {this.bar, this.max, this.note});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: tt.bodyMedium)),
          const SizedBox(width: Space.s),
          Text(value, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        if (bar != null && max != null && max! > 0) ...[
          const SizedBox(height: Space.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (bar! / max!).clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: cs.surfaceContainerHighest,
              color: cs.secondary,
            ),
          ),
        ],
        if (note != null) Text(note!, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

Widget _sub(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(top: Space.m, bottom: Space.xs),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );

class _UsabilityCard extends StatelessWidget {
  final UsabilitySummary u;
  const _UsabilityCard(this.u);

  @override
  Widget build(BuildContext context) {
    if (u.responses.isEmpty) {
      return const SectionCard(title: UtText.usabilityResults, child: Text(UtText.noData));
    }
    final sus = u.meanSus;
    final p = u.pssuq;
    final sat = u.satisfaction;
    final psm1 = u.statementMeans('psm1', UtText.psm1.length);
    final susItems = u.statementMeans('sus', UtText.sus.length);
    final comments = [
      for (final r in u.responses)
        for (final (k, label) in [('liked', 'Liked'), ('confusing', 'Confusing'), ('change', 'Change')])
          if (r.str(k).isNotEmpty) '${r.str('participantCode')} · $label: ${r.str(k)}',
      for (final r in u.responses)
        for (final t in r.tasks)
          if (t.comment.isNotEmpty) '${r.str('participantCode')} · Task ${t.task}: ${t.comment}',
    ];
    String pass(double? v, double target) => v == null ? '' : (v >= target ? ' · Pass' : ' · Fail');
    return SectionCard(
      title: UtText.usabilityResults,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Metric(UtText.participants, '${u.participants}'),
        _Metric(UtText.susLabel, '${_f(sus)}${pass(sus, kSusPass)}', bar: sus, max: 100, note: UtText.susTarget),
        if (p.overall != null) ...[
          _Metric(UtText.pssuqLabel, _f(p.overall, 2)),
          _Metric('System usefulness (SYSUSE)', _f(p.sysUse, 2)),
          _Metric('Information quality (INFOQUAL)', _f(p.infoQual, 2)),
          _Metric('Interface quality (INTERQUAL)', _f(p.interQual, 2)),
        ],
        _Metric(UtText.satisfactionLabel, '${_f(sat, 2)} (${_pct(u.satisfactionPct)})${pass(sat, kSatisfactionTarget)}',
            bar: sat, max: 5),
        _sub(context, UtText.perStatement),
        for (final (i, s) in UtText.psm1.indexed) _Metric('S${i + 1}. $s', _f(psm1[i], 2), bar: psm1[i], max: 5),
        for (final (i, s) in UtText.sus.indexed) _Metric('SUS${i + 1}. $s', _f(susItems[i], 2), bar: susItems[i], max: 5),
        _sub(context, UtText.perTask),
        for (var n = 1; n <= UtText.tasks.length; n++)
          Builder(builder: (c) {
            final t = u.task(n);
            final rates = completionRates(t);
            final ms = meanTaskTimeMs(t);
            return _Metric(
              '$n. ${UtText.tasks[n - 1].$1}',
              '${_pct(rates.strict)} / ${_pct(rates.lenient)}',
              bar: rates.strict,
              max: 100,
              note: 'Completed without help / with help · time ${ms == null ? '-' : '${(ms / 1000).toStringAsFixed(1)} s'}'
                  ' · stuck ${_f(meanStuck(t), 2)} of 2 (not stuck ${_pct(notStuckShare(t))}) · ease ${_f(meanEase(t), 2)} of 5'
                  ' · ${rates.attempted} attempted',
            );
          }),
        if (comments.isNotEmpty) ...[
          _sub(context, UtText.comments),
          for (final c in comments)
            Padding(padding: const EdgeInsets.symmetric(vertical: Space.xs), child: SelectableText(c)),
        ],
      ]),
    );
  }
}

class _QuickCard extends StatelessWidget {
  final List<UtResponse> quick;
  const _QuickCard(this.quick);

  @override
  Widget build(BuildContext context) {
    if (quick.isEmpty) return const SectionCard(title: UtText.quickResults, child: Text(UtText.noData));
    final ratings = [for (final r in quick) if (r.data['rating'] case final num v) v.toDouble()];
    final mean = ratings.isEmpty ? null : ratings.reduce((a, b) => a + b) / ratings.length;
    return SectionCard(
      title: UtText.quickResults,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Metric('Responses', '${quick.length}'),
        _Metric('Mean rating (out of 5)', _f(mean, 2), bar: mean, max: 5),
        for (final (k, label) in UtText.quickCategories)
          if (quick.where((r) => r.str('category') == k).length case final n when n > 0)
            _Metric(label, '$n', bar: n.toDouble(), max: quick.length.toDouble()),
        for (final r in quick)
          if (r.str('comment').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: SelectableText('${r.str('participantCode')} · ${r.str('category')}: ${r.str('comment')}'),
            ),
      ]),
    );
  }
}

class _HeuristicCard extends StatelessWidget {
  final int evaluators;
  final List<HeuristicSummary> hs;
  final List<HeuristicIssue> all;
  const _HeuristicCard({required this.evaluators, required this.hs, required this.all});

  @override
  Widget build(BuildContext context) {
    if (evaluators == 0) return const SectionCard(title: UtText.heuristicResults, child: Text(UtText.noData));
    final cs = Theme.of(context).colorScheme;
    return SectionCard(
      title: UtText.heuristicResults,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Metric(UtText.evaluators, '$evaluators'),
        for (final h in hs)
          _Metric(
            'H${h.heuristic}. ${UtText.heuristics[h.heuristic - 1].$1}',
            '${h.count} issues',
            bar: h.maxSeverity?.toDouble() ?? 0,
            max: 4,
            note: h.count == 0
                ? 'No issues'
                : 'Mean severity ${_f(h.meanSeverity, 1)} · max ${h.maxSeverity}'
                    ' · top: ${h.issues.take(3).map((i) => i.text).join('; ')}',
          ),
        _sub(context, UtText.allIssues),
        for (final i in issuesBySeverity(all))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: SelectableText.rich(TextSpan(children: [
              TextSpan(text: '${i.severity} · H${i.heuristic} · ${i.screen}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: i.text),
              if (i.recommendation.isNotEmpty)
                TextSpan(text: '\nRecommendation: ${i.recommendation}', style: TextStyle(color: cs.onSurfaceVariant)),
            ])),
          ),
      ]),
    );
  }
}

/// The three Chapter 4 tables as tab-separated text (pastes into Word or a spreadsheet as a table), each with Copy.
class ChapterTablesPage extends StatelessWidget {
  final UsabilitySummary usability;
  final List<HeuristicSummary> heuristics;
  const ChapterTablesPage({super.key, required this.usability, required this.heuristics});

  @override
  Widget build(BuildContext context) {
    final tables = [
      ('(a) Task results', taskTable(usability, [for (final t in UtText.tasks) t.$1])),
      ('(b) Usability targets', metricTable(usability)),
      ('(c) Heuristic evaluation', heuristicTable(heuristics, [for (final h in UtText.heuristics) h.$1])),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text(UtText.chapterTables)),
      body: ListView(padding: const EdgeInsets.all(Space.m), children: [
        for (final (title, text) in tables) ...[
          SectionCard(
            title: title,
            trailing: TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted) showSnack(context, UtText.copied);
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text(UtText.copy),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ),
          ),
          const SizedBox(height: Space.m),
        ],
      ]),
    );
  }
}
