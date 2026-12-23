// Expert review (heuristic evaluation without users): Nielsen's 10 heuristics in the NN/g workbook layout, each with
// "No issue found" or issues (screen, problem, severity 0 to 4, recommendation); sent as one response.
import 'package:flutter/material.dart';
import '../../models/user_testing.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/sheet.dart';
import 'testing_widgets.dart';

/// Builds the heuristic response.
Map<String, dynamic> heuristicAnswers(
        {required DateTime date, String focus = '', required Set<int> noIssue, required List<HeuristicIssue> issues}) =>
    {
      'product': UtText.productName,
      'date': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      if (focus.trim().isNotEmpty) 'focus': focus.trim().length > 300 ? focus.trim().substring(0, 300) : focus.trim(),
      'noIssue': [...noIssue]..sort(),
      'issues': [for (final i in issues) i.toMap()],
      'maxSeverity': ?issuesBySeverity(issues).firstOrNull?.severity,
    };

class ExpertReviewPage extends StatefulWidget {
  const ExpertReviewPage({super.key});

  @override
  State<ExpertReviewPage> createState() => _ExpertReviewPageState();
}

class _ExpertReviewPageState extends State<ExpertReviewPage> {
  final _code = TextEditingController();
  final _focus = TextEditingController();
  final _date = DateTime.now();
  final _noIssue = <int>{};
  final _issues = <HeuristicIssue>[];
  bool _codeError = false;
  SendOutcome? _sent;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    UserTesting.instance.code().then((c) {
      if (mounted && c != null && _code.text.isEmpty) _code.text = c;
    });
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    final o = await UserTesting.instance.submit(
        'heuristic', heuristicAnswers(date: _date, focus: _focus.text, noIssue: _noIssue, issues: _issues),
        code: _code.text);
    if (mounted) setState(() => _sent = o);
  }

  Future<void> _editIssue(int h, [int? index]) async {
    final issue = await showKeihiSheet<HeuristicIssue>(context,
        tall: true, builder: (c) => IssueSheet(heuristic: h, initial: index == null ? null : _issues[index]));
    if (issue == null || !mounted) return;
    setState(() {
      if (index == null) {
        _issues.add(issue);
      } else {
        _issues[index] = issue;
      }
      _noIssue.remove(h);
    });
  }

  FlowStep _header() => FlowStep(
        question: UtText.expertIntroTitle,
        note: UtText.expertIntroBody,
        body: (c, next) {
          final tt = Theme.of(c).textTheme;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _code,
              maxLength: 8,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: UtText.evaluatorCode, errorText: _codeError ? UtText.codeError : null),
            ),
            const SizedBox(height: Space.s),
            Text('${UtText.dateLabel}: ${formatDay(_date)}', style: tt.bodyLarge),
            const SizedBox(height: Space.xs),
            Text('${UtText.productLabel}: ${UtText.productName}', style: tt.bodyLarge),
            const SizedBox(height: Space.m),
            TextField(
              controller: _focus,
              maxLength: 300,
              decoration: const InputDecoration(labelText: UtText.focusLabel),
            ),
            const SizedBox(height: Space.m),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () {
                final ok = normaliseParticipantCode(_code.text) != null;
                setState(() => _codeError = !ok);
                if (ok) next();
              },
              child: const Text(UtText.beginReview),
            ),
          ]);
        },
      );

  FlowStep _heuristic(int h) {
    final (name, description, questions) = UtText.heuristics[h - 1];
    return FlowStep(
      question: name,
      note: description,
      body: (c, next) {
        final cs = Theme.of(c).colorScheme;
        final tt = Theme.of(c).textTheme;
        final mine = [for (final (i, x) in _issues.indexed) if (x.heuristic == h) (i, x)];
        final ready = _noIssue.contains(h) || mine.isNotEmpty;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(UtText.guidingQuestions, style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: Space.xs),
          for (final q in questions)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const ExcludeSemantics(child: Text('•  ')),
                Expanded(child: Text(q, style: tt.bodyLarge)),
              ]),
            ),
          const SizedBox(height: Space.m),
          BigChoice(
            label: UtText.noIssue,
            icon: Icons.check_circle_outline_rounded,
            selected: _noIssue.contains(h),
            onTap: () => setState(() => _noIssue.contains(h) ? _noIssue.remove(h) : _noIssue.add(h)),
          ),
          for (final (i, issue) in mine)
            Card(
              margin: const EdgeInsets.only(top: Space.s),
              child: ListTile(
                minTileHeight: 56,
                title: Text(issue.text),
                subtitle: Text('${issue.screen} · ${issue.severity} ${UtText.severities[issue.severity].$1}'),
                trailing: IconButton(
                  tooltip: UtText.deleteIssue,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _issues.removeAt(i)),
                ),
                onTap: () => _editIssue(h, i),
              ),
            ),
          const SizedBox(height: Space.s),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: _issues.length >= kMaxIssues ? null : () => _editIssue(h),
            icon: const Icon(Icons.add),
            label: const Text(UtText.addIssue),
          ),
          const SizedBox(height: Space.l),
          if (!ready)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Text(UtText.markOrAdd, textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: ready ? next : null,
            child: Text(h == 10 ? UtText.sendReview : UtText.next),
          ),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_sent != null) {
      return Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false),
        body: SafeArea(child: ThanksView(outcome: _sent!, onDone: () => Navigator.pop(context))),
      );
    }
    if (_sending) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return StepFlow(onFinished: _send, steps: [_header(), for (var h = 1; h <= 10; h++) _heuristic(h)]);
  }
}

/// Adds or edits one issue: the screen, the problem, how bad it is (0 to 4) and a recommendation.
class IssueSheet extends StatefulWidget {
  final int heuristic;
  final HeuristicIssue? initial;
  const IssueSheet({super.key, required this.heuristic, this.initial});

  @override
  State<IssueSheet> createState() => _IssueSheetState();
}

class _IssueSheetState extends State<IssueSheet> {
  late String _screen = widget.initial?.screen ?? UtText.screens.first;
  late final _text = TextEditingController(text: widget.initial?.text);
  late final _rec = TextEditingController(text: widget.initial?.recommendation);
  late int _severity = widget.initial?.severity ?? 2;
  bool _needsText = false;

  @override
  void dispose() {
    _text.dispose();
    _rec.dispose();
    super.dispose();
  }

  void _save() {
    if (_text.text.trim().isEmpty) return setState(() => _needsText = true);
    confirmSheet(context, HeuristicIssue(widget.heuristic, _screen, _text.text.trim(), _severity, _rec.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SheetBody(
      title: '${UtText.issueTitle}: H${widget.heuristic} ${UtText.heuristics[widget.heuristic - 1].$1}',
      body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
          initialValue: _screen,
          isExpanded: true,
          decoration: const InputDecoration(labelText: UtText.screenLabel),
          items: [for (final s in UtText.screens) DropdownMenuItem(value: s, child: Text(s))],
          onChanged: (v) => setState(() => _screen = v ?? _screen),
        ),
        const SizedBox(height: Space.m),
        TextField(
          controller: _text,
          maxLength: 300,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) {
            if (_needsText) setState(() => _needsText = false);
          },
          decoration: InputDecoration(labelText: UtText.issueText, errorText: _needsText ? UtText.issueNeedsText : null),
        ),
        const SizedBox(height: Space.s),
        Text(UtText.severityLabel, style: tt.titleSmall),
        const SizedBox(height: Space.s),
        for (final (i, (label, note)) in UtText.severities.indexed) ...[
          BigChoice(
            label: '$i  $label${note.isEmpty ? '' : ' ($note)'}',
            selected: _severity == i,
            onTap: () => setState(() => _severity = i),
          ),
          const SizedBox(height: Space.s),
        ],
        const SizedBox(height: Space.s),
        TextField(
          controller: _rec,
          maxLength: 300,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: UtText.recommendation),
        ),
      ]),
      actions: [
        FilledButton(onPressed: _save, child: const Text(UtText.saveIssue)),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text(UtText.cancel)),
      ],
    );
  }
}
