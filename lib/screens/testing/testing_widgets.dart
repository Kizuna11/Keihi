// Shared parts of the user-testing screens: one-question steps with a thin progress bar, big answer buttons, faces,
// a pulsing "in progress" dot and the thank-you view.
import 'package:flutter/material.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/motion.dart';

/// Five faces, very bad (or very hard) to very good (or very easy).
const kFaces = [
  Icons.sentiment_very_dissatisfied_rounded,
  Icons.sentiment_dissatisfied_rounded,
  Icons.sentiment_neutral_rounded,
  Icons.sentiment_satisfied_rounded,
  Icons.sentiment_very_satisfied_rounded,
];

/// A full-width answer button, at least 56 dp tall, with an optional icon. [selected] fills it in the tonal colour.
class BigChoice extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  final String? semanticLabel;
  const BigChoice({super.key, required this.label, this.icon, this.selected = false, required this.onTap, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.98,
        child: Material(
          color: selected ? cs.secondaryContainer : cs.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
              borderRadius: Radii.medium,
              side: BorderSide(color: selected ? cs.onSecondaryContainer : Colors.transparent, width: 1.5)),
          child: InkWell(
            customBorder: RoundedRectangleBorder(borderRadius: Radii.medium),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                child: Row(children: [
                  if (icon != null) ...[
                    Icon(icon, size: 28, color: selected ? cs.onSecondaryContainer : cs.onSurfaceVariant),
                    const SizedBox(width: Space.m),
                  ],
                  Expanded(
                    child: Text(label,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: selected ? cs.onSecondaryContainer : cs.onSurface, fontWeight: FontWeight.w600)),
                  ),
                  if (selected) Icon(Icons.check_rounded, color: cs.onSecondaryContainer),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A column of [BigChoice]s. A tap shows the choice, then calls [onPick] after a short beat (at once when animations
/// are reduced), so the step can move on by itself.
class ChoiceColumn extends StatefulWidget {
  final List<String> labels;
  final List<IconData>? icons;
  final int? initial; // index of the earlier answer, when the tester came back
  final ValueChanged<int> onPick;
  final List<String>? semanticLabels;
  const ChoiceColumn({super.key, required this.labels, this.icons, this.initial, required this.onPick, this.semanticLabels});

  @override
  State<ChoiceColumn> createState() => _ChoiceColumnState();
}

class _ChoiceColumnState extends State<ChoiceColumn> {
  late int? _picked = widget.initial;
  bool _busy = false;

  Future<void> _tap(int i) async {
    if (_busy) return;
    _busy = true;
    setState(() => _picked = i);
    if (!MediaQuery.disableAnimationsOf(context)) await Future<void>.delayed(Motion.medium);
    if (mounted) widget.onPick(i);
    _busy = false;
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < widget.labels.length; i++) ...[
          if (i > 0) const SizedBox(height: Space.s),
          BigChoice(
            label: widget.labels[i],
            icon: widget.icons?[i],
            selected: _picked == i,
            semanticLabel: widget.semanticLabels?[i],
            onTap: () => _tap(i),
          ),
        ],
      ]);
}

/// One step of a [StepFlow]: a short question and its answers. [skipLabel] shows a Skip button that moves on by
/// [skipCount] steps (for example the whole optional part).
class FlowStep {
  final String question;
  final String? note;
  final Widget Function(BuildContext context, VoidCallback next) body;
  final String? skipLabel;
  final int skipCount;
  const FlowStep({required this.question, this.note, required this.body, this.skipLabel, this.skipCount = 1});
}

/// Shows [steps] one per screen with a thin progress bar and "3 of 10". The Back arrow goes to the step before (or
/// leaves on the first). After the last step [onFinished] runs.
class StepFlow extends StatefulWidget {
  final List<FlowStep> steps;
  final VoidCallback onFinished;
  final VoidCallback? onLeave; // the Back arrow on the first step; pops by default
  const StepFlow({super.key, required this.steps, required this.onFinished, this.onLeave});

  @override
  State<StepFlow> createState() => StepFlowState();
}

class StepFlowState extends State<StepFlow> {
  int _i = 0;
  int get index => _i;

  void _go(int to) {
    if (to >= widget.steps.length) return widget.onFinished();
    setState(() => _i = to);
  }

  void _back() {
    if (_i == 0) {
      widget.onLeave != null ? widget.onLeave!() : Navigator.maybePop(context);
    } else {
      setState(() => _i--);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final n = widget.steps.length;
    final step = widget.steps[_i];
    return PopScope(
      canPop: _i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _back),
          title: Text(UtText.stepOf(_i + 1, n), style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant)),
          centerTitle: true,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: Semantics(
              label: UtText.stepOf(_i + 1, n),
              child: LinearProgressIndicator(
                value: (_i + 1) / n,
                minHeight: 4,
                backgroundColor: cs.surfaceContainerHighest,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: FadeSwitcher(
            child: KeyedSubtree(
              key: ValueKey(_i),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.m),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Semantics(header: true, child: Text(step.question, style: tt.headlineSmall)),
                      if (step.note != null) ...[
                        const SizedBox(height: Space.s),
                        Text(step.note!, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                      const SizedBox(height: Space.l),
                      step.body(context, () => _go(_i + 1)),
                    ]),
                  ),
                ),
                if (step.skipLabel != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.m),
                    child: TextButton(
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: () => _go(_i + step.skipCount),
                      child: Text(step.skipLabel!),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// An optional text answer with a Next button (Skip sits under it, from the step).
class TextAnswer extends StatefulWidget {
  final String initial;
  final int maxLength;
  final String hint;
  final String nextLabel;
  final ValueChanged<String> onDone;
  const TextAnswer(
      {super.key, this.initial = '', required this.maxLength, required this.hint, this.nextLabel = UtText.next, required this.onDone});

  @override
  State<TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<TextAnswer> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _c,
          maxLength: widget.maxLength,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: widget.hint),
        ),
        const SizedBox(height: Space.m),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () => widget.onDone(_c.text.trim()),
          child: Text(widget.nextLabel),
        ),
      ]);
}

/// An optional text answer with no typing unless the tester asks for it: a big Skip and "Add a comment"; the second
/// shows the text box and Next. Skip answers with an empty string.
class OptionalText extends StatefulWidget {
  final String initial;
  final int maxLength;
  final String nextLabel;
  final ValueChanged<String> onDone;
  const OptionalText(
      {super.key, this.initial = '', required this.maxLength, this.nextLabel = UtText.next, required this.onDone});

  @override
  State<OptionalText> createState() => _OptionalTextState();
}

class _OptionalTextState extends State<OptionalText> {
  late bool _typing = widget.initial.isNotEmpty;

  @override
  Widget build(BuildContext context) => _typing
      ? TextAnswer(initial: widget.initial, maxLength: widget.maxLength, hint: UtText.openHint, nextLabel: widget.nextLabel, onDone: widget.onDone)
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          BigChoice(label: UtText.skip, icon: Icons.arrow_forward_rounded, onTap: () => widget.onDone('')),
          const SizedBox(height: Space.s),
          BigChoice(label: UtText.addComment, icon: Icons.edit_outlined, onTap: () => setState(() => _typing = true)),
        ]);
}

/// A big check mark on a soft circle, for "Thank you!". It pops in, or just shows when animations are reduced.
class DoneCheck extends StatelessWidget {
  const DoneCheck({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mark = Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(color: cs.secondaryContainer, shape: BoxShape.circle),
      child: Icon(Icons.check_rounded, size: 52, color: context.brand.good),
    );
    if (MediaQuery.disableAnimationsOf(context)) return ExcludeSemantics(child: mark);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: Motion.medium,
        curve: Curves.easeOutBack,
        builder: (c, v, child) => Transform.scale(scale: v, child: child),
        child: mark,
      ),
    );
  }
}

/// A small dot that softly pulses while a task runs (still when animations are reduced). No clock is shown.
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key});

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
        child: Container(
            width: 10, height: 10, decoration: BoxDecoration(color: context.brand.good, shape: BoxShape.circle)),
      );
}

/// The friendly message for how a send went.
String sendMessage(SendOutcome o) => switch (o) {
      SendOutcome.sent || SendOutcome.disabled => UtText.thanksSent,
      SendOutcome.queued => UtText.thanksQueued,
      SendOutcome.failed => UserTesting.instance.lastError == null
          ? UtText.thanksLater
          : '${UtText.thanksLater}\n(${UserTesting.instance.lastError})',
      SendOutcome.limit => UtText.thanksLimit,
    };

/// The thank-you screen body: the happy mascot, "Thank you!", how the send went and Done.
class ThanksView extends StatelessWidget {
  final SendOutcome outcome;
  final VoidCallback onDone;
  const ThanksView({super.key, required this.outcome, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: Mascot(size: 96, expression: MascotExpression.happy)),
          const SizedBox(height: Space.l),
          Text(UtText.thanksTitle, style: tt.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: Space.s),
          Text(sendMessage(outcome), style: tt.bodyLarge, textAlign: TextAlign.center),
          const SizedBox(height: Space.xl),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: onDone,
            child: const Text(UtText.done),
          ),
        ]),
      ),
    );
  }
}
