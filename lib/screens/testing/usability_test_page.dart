// The usability test: five tasks (silently timed, self-reported), then the satisfaction and usability statements,
// the optional PSSUQ part and three open questions, one per screen; sent as one response with its scores.
import 'package:flutter/material.dart';
import '../../config/feature_flags.dart';
import '../../models/user_testing.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/motion.dart';
import 'tester_setup.dart';
import 'testing_widgets.dart';

/// The task checklist. Start records the time on the phone (it survives leaving this screen to do the task);
/// "I'm done" asks how it went.
class UsabilityTestPage extends StatefulWidget {
  const UsabilityTestPage({super.key});

  @override
  State<UsabilityTestPage> createState() => _UsabilityTestPageState();
}

class _UsabilityTestPageState extends State<UsabilityTestPage> {
  final _ut = UserTesting.instance;
  Map<int, TaskResult> _results = {};
  Set<int> _running = {};
  String _code = '';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await _ut.taskResults();
    final running = {for (var n = 1; n <= UtText.tasks.length; n++) if (await _ut.isRunning(n)) n};
    final code = await _ut.code() ?? '';
    if (mounted) {
      setState(() {
        _results = results;
        _running = running;
        _code = code;
        _loaded = true;
      });
    }
  }

  Future<void> _start(int n) async {
    await _ut.startTask(n);
    await _load();
  }

  Future<void> _cancel(int n) async {
    await _ut.cancelTask(n);
    await _load();
  }

  Future<void> _done(int n) async {
    final ms = await _ut.elapsed(n);
    if (!mounted) return;
    final r = await Navigator.push<TaskResult>(context, MaterialPageRoute(builder: (_) => TaskQuestionsPage(task: n, timeMs: ms)));
    if (r != null) await _ut.saveTaskResult(r);
    await _load();
  }

  Future<void> _skipRegistered() async {
    await _ut.saveTaskResult(const TaskResult(1, TaskOutcome.skipped));
    await _load();
  }

  Future<void> _changeTester() async {
    final ok = await confirmDialog(context,
        title: UtText.changeTesterTitle, body: UtText.changeTesterBody, confirmLabel: UtText.changeTester);
    if (!ok || !mounted) return;
    await _ut.resetTester();
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (!await ensureTester(context)) {
      nav.pop();
      return;
    }
    await _load();
  }

  Future<void> _questions() async {
    final sent = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => QuestionnairePage(tasks: _results)));
    if (sent == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final allDone = _results.length == UtText.tasks.length;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: !_loaded
            ? const SizedBox.shrink()
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m), children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s),
                      child: Semantics(header: true, child: Text(UtText.tasksTitle, style: tt.headlineMedium)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, 0),
                      child: Text(UtText.tasksSubtitle, style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                    ),
                    Row(children: [
                      const SizedBox(width: Space.s),
                      Expanded(
                          child: Text('${UtText.testingAs} $_code',
                              style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant))),
                      TextButton(
                          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                          onPressed: _changeTester,
                          child: const Text(UtText.changeTester)),
                    ]),
                    StaggerScope(
                      child: Column(children: [
                        for (var n = 1; n <= UtText.tasks.length; n++)
                          Stagger(
                            index: n - 1,
                            child: _TaskCard(
                              n: n,
                              result: _results[n],
                              running: _running.contains(n),
                              onStart: () => _start(n),
                              onDone: () => _done(n),
                              onCancel: () => _cancel(n),
                              onSkip: n == 1 ? _skipRegistered : null,
                            ),
                          ),
                      ]),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!allDone)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Space.s),
                        child: Text(UtText.finishTasksFirst,
                            textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                      ),
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                      onPressed: allDone ? _questions : null,
                      child: const Text(UtText.nextQuestions),
                    ),
                  ]),
                ),
              ]),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final int n;
  final TaskResult? result;
  final bool running;
  final VoidCallback onStart, onDone, onCancel;
  final VoidCallback? onSkip;
  const _TaskCard(
      {required this.n,
      required this.result,
      required this.running,
      required this.onStart,
      required this.onDone,
      required this.onCancel,
      this.onSkip});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final (title, body) = UtText.tasks[n - 1];
    final r = result;
    const tall = Size(48, 48);
    return Card(
      margin: const EdgeInsets.only(top: Space.m),
      child: Padding(
        padding: const EdgeInsets.all(Space.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (r != null)
              Padding(
                padding: const EdgeInsets.only(right: Space.s),
                child: Icon(r.outcome == TaskOutcome.skipped ? Icons.redo_rounded : Icons.check_circle_rounded,
                    color: r.outcome == TaskOutcome.skipped ? cs.onSurfaceVariant : context.brand.good),
              ),
            Expanded(child: Text(title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: Space.xs),
          Text(body, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: Space.m),
          if (r != null)
            Text(r.outcome == TaskOutcome.skipped ? UtText.skipped : UtText.outcomes[r.outcome.index],
                style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant))
          else if (running) ...[
            Row(children: [
              const PulsingDot(),
              const SizedBox(width: Space.s),
              Text(UtText.running, style: tt.labelLarge),
            ]),
            const SizedBox(height: Space.s),
            Wrap(spacing: Space.s, runSpacing: Space.s, children: [
              FilledButton.tonal(style: FilledButton.styleFrom(minimumSize: tall), onPressed: onDone, child: const Text(UtText.imDone)),
              TextButton(style: TextButton.styleFrom(minimumSize: tall), onPressed: onCancel, child: const Text(UtText.cancel)),
            ]),
          ] else
            Wrap(spacing: Space.s, runSpacing: Space.s, children: [
              FilledButton.tonal(style: FilledButton.styleFrom(minimumSize: tall), onPressed: onStart, child: const Text(UtText.start)),
              if (onSkip != null)
                TextButton(style: TextButton.styleFrom(minimumSize: tall), onPressed: onSkip, child: const Text(UtText.skipRegistered)),
            ]),
        ]),
      ),
    );
  }
}

/// After "I'm done": how it went, whether they got stuck, how easy it was (five faces) and an optional comment.
/// Pops the [TaskResult].
class TaskQuestionsPage extends StatefulWidget {
  final int task;
  final int? timeMs;
  const TaskQuestionsPage({super.key, required this.task, this.timeMs});

  @override
  State<TaskQuestionsPage> createState() => _TaskQuestionsPageState();
}

class _TaskQuestionsPageState extends State<TaskQuestionsPage> {
  int? _outcome, _stuck, _ease;
  String _comment = '';

  void _finish() => Navigator.pop(
      context,
      TaskResult(widget.task, TaskOutcome.values[_outcome ?? 2],
          stuck: _stuck, ease: _ease == null ? null : _ease! + 1, timeMs: widget.timeMs, comment: _comment));

  @override
  Widget build(BuildContext context) => StepFlow(onFinished: _finish, steps: [
        FlowStep(
          question: UtText.outcomeQuestion,
          note: UtText.tasks[widget.task - 1].$1,
          body: (c, next) => ChoiceColumn(
              labels: UtText.outcomes,
              initial: _outcome,
              onPick: (i) {
                _outcome = i;
                next();
              }),
        ),
        FlowStep(
          question: UtText.stuckQuestion,
          body: (c, next) => ChoiceColumn(
              labels: UtText.stuck,
              initial: _stuck,
              onPick: (i) {
                _stuck = i;
                next();
              }),
        ),
        FlowStep(
          question: UtText.easeQuestion,
          body: (c, next) => ChoiceColumn(
              labels: UtText.easeFaces,
              icons: kFaces,
              initial: _ease,
              onPick: (i) {
                _ease = i;
                next();
              }),
        ),
        FlowStep(
          question: UtText.taskComment,
          skipLabel: UtText.skip,
          body: (c, next) => TextAnswer(
              initial: _comment,
              maxLength: 200,
              hint: UtText.openHint,
              onDone: (s) {
                _comment = s;
                next();
              }),
        ),
      ]);
}

/// Builds the usability response: the raw answers and the computed scores (shown only to the researcher).
Map<String, dynamic> usabilityAnswers(
    {required List<TaskResult> tasks,
    required List<int?> psm1,
    required List<int?> sus,
    List<int?>? pssuq,
    List<String> open = const ['', '', '']}) {
  final p = pssuq == null ? null : PssuqScores.of(pssuq);
  final rates = completionRates(tasks);
  final time = meanTaskTimeMs(tasks);
  String? clip(String s) => s.trim().isEmpty ? null : (s.trim().length > 300 ? s.trim().substring(0, 300) : s.trim());
  return {
    'tasks': [for (final t in tasks) t.toMap()],
    'psm1': psm1,
    'sus': sus,
    if (pssuq != null) 'pssuq': [for (final v in pssuq) v ?? 0], // 0: not applicable or not answered
    'liked': ?clip(open[0]),
    'confusing': ?clip(open[1]),
    'change': ?clip(open[2]),
    'susScore': ?susScore(sus),
    'satisfactionPct': ?satisfactionPercent(psm1),
    'satisfactionMean': ?satisfactionMean(psm1),
    'pssuqOverall': ?p?.overall,
    'sysUse': ?p?.sysUse,
    'infoQual': ?p?.infoQual,
    'interQual': ?p?.interQual,
    'completionStrict': ?rates.strict,
    'completionLenient': ?rates.lenient,
    'meanTaskTimeS': ?(time == null ? null : time / 1000),
  };
}

/// The statements, one per screen, then the open questions; sends on the last one and shows the thank-you.
class QuestionnairePage extends StatefulWidget {
  final Map<int, TaskResult> tasks;
  final bool includePssuq;
  const QuestionnairePage({super.key, required this.tasks, this.includePssuq = kIncludePssuq});

  @override
  State<QuestionnairePage> createState() => _QuestionnairePageState();
}

class _QuestionnairePageState extends State<QuestionnairePage> {
  final _psm1 = List<int?>.filled(UtText.psm1.length, null);
  final _sus = List<int?>.filled(UtText.sus.length, null);
  final _pssuq = List<int?>.filled(UtText.pssuq.length, null);
  final _open = List<String>.filled(3, '');
  SendOutcome? _sent;
  bool _sending = false;

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    final tasks = [for (var n = 1; n <= UtText.tasks.length; n++) ?widget.tasks[n]];
    final answers = usabilityAnswers(
        tasks: tasks, psm1: _psm1, sus: _sus, pssuq: widget.includePssuq ? _pssuq : null, open: _open);
    final o = await UserTesting.instance.submit('usability', answers);
    if (o != SendOutcome.limit) await UserTesting.instance.clearTasks();
    if (mounted) setState(() => _sent = o);
  }

  FlowStep _agree(String q, List<int?> into, int i) => FlowStep(
        question: q,
        body: (c, next) => ChoiceColumn(
            labels: UtText.agree,
            initial: into[i] == null ? null : into[i]! - 1,
            onPick: (k) {
              into[i] = k + 1;
              next();
            }),
      );

  FlowStep _pssuqStep(int i) => FlowStep(
        question: UtText.pssuq[i],
        skipLabel: UtText.skipPart,
        skipCount: UtText.pssuq.length - i,
        body: (c, next) => ChoiceColumn(
          // Seven points with words at the two ends only, then Not applicable (stored 0).
          labels: [
            UtText.pssuqAgree,
            for (var k = 1; k < 6; k++) '',
            UtText.pssuqDisagree,
            UtText.notApplicable,
          ],
          icons: [for (var k = 0; k < 7; k++) Icons.circle_outlined, Icons.remove_rounded],
          semanticLabels: [...UtText.pssuqPoints, UtText.notApplicable],
          initial: switch (_pssuq[i]) { null => null, 0 => 7, final v => v - 1 },
          onPick: (k) {
            _pssuq[i] = k == 7 ? 0 : k + 1;
            next();
          },
        ),
      );

  FlowStep _openStep(int i) => FlowStep(
        question: UtText.open[i],
        skipLabel: UtText.skip,
        body: (c, next) => TextAnswer(
            initial: _open[i],
            maxLength: 300,
            hint: UtText.openHint,
            nextLabel: i == 2 ? UtText.finish : UtText.next,
            onDone: (s) {
              _open[i] = s;
              next();
            }),
      );

  @override
  Widget build(BuildContext context) {
    if (_sent != null) {
      return Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false),
        body: SafeArea(child: ThanksView(outcome: _sent!, onDone: () => Navigator.pop(context, true))),
      );
    }
    if (_sending) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return StepFlow(onFinished: _send, steps: [
      for (var i = 0; i < UtText.psm1.length; i++) _agree(UtText.psm1[i], _psm1, i),
      for (var i = 0; i < UtText.sus.length; i++) _agree(UtText.sus[i], _sus, i),
      if (widget.includePssuq)
        for (var i = 0; i < UtText.pssuq.length; i++) _pssuqStep(i),
      for (var i = 0; i < 3; i++) _openStep(i),
    ]);
  }
}

/// Shows [page] after the consent, code and About you steps (when they are still needed).
Future<void> openTesting(BuildContext context, Widget page) async {
  if (!await ensureTester(context) || !context.mounted) return;
  await openPage(context, page);
}
