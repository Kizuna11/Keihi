// Ask Keihi (from the Ledger's bar and Settings > AI and scanning): questions about your receipts, answered from a compact summary of them. In memory only.
import 'package:flutter/material.dart';
import '../../models/txn.dart';
import '../../services/ask_keihi.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/large_title.dart';
import '../../widgets/mascot.dart';
import '../../widgets/motion.dart';
import '../../widgets/skeleton.dart';

/// Reads the signed-in user's transactions and shows [AskKeihiView].
class AskKeihiPage extends StatefulWidget {
  const AskKeihiPage({super.key});

  @override
  State<AskKeihiPage> createState() => _AskKeihiPageState();
}

class _AskKeihiPageState extends State<AskKeihiPage> {
  final _txns = Repo.txns();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Txn>>(
        stream: _txns,
        builder: (c, s) => AskKeihiView(txns: s.data ?? const [], ask: (q, all) => askKeihi(q, all)),
      );
}

/// One line of the chat. A failed answer keeps its [question] for Retry.
class AskMessage {
  final bool fromUser;
  final String text;
  final AiProblem? problem;
  final String? question;
  const AskMessage.user(this.text)
      : fromUser = true,
        problem = null,
        question = null;
  const AskMessage.answer(this.text)
      : fromUser = false,
        problem = null,
        question = null;
  AskMessage.failed(AiProblem this.problem, String this.question)
      : fromUser = false,
        text = aiProblemText(problem);
}

class AskKeihiView extends StatefulWidget {
  final List<Txn> txns;
  final Future<AiReply> Function(String question, List<Txn> all) ask;
  const AskKeihiView({super.key, required this.txns, required this.ask});

  @override
  State<AskKeihiView> createState() => _AskKeihiViewState();
}

class _AskKeihiViewState extends State<AskKeihiView> {
  final _field = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <AskMessage>[]; // never saved
  bool _thinking = false;

  @override
  void dispose() {
    _field.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String question, {bool retry = false}) async {
    final q = question.trim();
    if (q.isEmpty || _thinking) return;
    _field.clear();
    setState(() {
      if (retry) {
        _messages.removeLast(); // the failed answer
      } else {
        _messages.add(AskMessage.user(q));
      }
      _thinking = true;
    });
    _toEnd();
    final reply = await widget.ask(q, widget.txns);
    if (!mounted) return;
    setState(() {
      _thinking = false;
      _messages.add(reply.text != null ? AskMessage.answer(reply.text!) : AskMessage.failed(reply.problem!, q));
    });
    _toEnd();
  }

  /// Keeps the newest message in view (a jump when animations are reduced).
  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        if (MediaQuery.disableAnimationsOf(context)) {
          _scroll.jumpTo(end);
        } else {
          _scroll.animateTo(end, duration: Motion.medium, curve: Motion.curve);
        }
      });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return LargeTitlePage(
      controller: _scroll,
      title: 'Ask Keihi',
      subtitle: 'Questions about your spending, answered from your own receipts.',
      actions: [
        if (_messages.isNotEmpty)
          TextButton(onPressed: _thinking ? null : () => setState(_messages.clear), child: const Text('Clear')),
      ],
      bottomBar: _InputBar(controller: _field, enabled: !_thinking, onSend: () => _send(_field.text)),
      children: [
        if (_messages.isEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
            child: Row(children: [
              const Mascot(size: 64, expression: MascotExpression.wink),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(
                    widget.txns.isEmpty
                        ? 'Save a few receipts first, then ask me about them.'
                        : 'Ask me about your receipts. I only look at what you have saved.',
                    style: tt.bodyLarge),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: Wrap(spacing: Space.s, runSpacing: Space.s, children: [
              for (final q in kAskSuggestions)
                ActionChip(
                  label: Text(q),
                  onPressed: () => _send(q),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
            ]),
          ),
        ],
        for (final m in _messages) _Bubble(m, onRetry: m.problem == null ? null : () => _send(m.question!, retry: true)),
        if (_thinking)
          Semantics(
            liveRegion: true,
            label: 'Keihi is thinking',
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Mascot(size: 36, expression: MascotExpression.reading),
                const SizedBox(width: Space.s),
                // The answer's shape, shimmering, while it is written.
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Looking at your receipts...', style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: Space.s),
                    const LinesSkeleton(lines: 2),
                  ]),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final AskMessage m;
  final VoidCallback? onRetry;
  const _Bubble(this.m, {this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 520),
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s + 2),
      decoration: BoxDecoration(
        color: m.fromUser ? cs.secondaryContainer : (m.problem != null ? cs.errorContainer : cs.surfaceContainerHigh),
        borderRadius: Radii.medium,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m.text,
            style: money(tt.bodyLarge)?.copyWith(
                color: m.fromUser ? cs.onSecondaryContainer : (m.problem != null ? cs.onErrorContainer : cs.onSurface))),
        if (onRetry != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
                onPressed: onRetry,
                icon: Icon(Icons.refresh, color: cs.onErrorContainer),
                label: Text('Retry', style: TextStyle(color: cs.onErrorContainer))),
          ),
      ]),
    );
    return Semantics(
      label: m.fromUser ? 'You asked' : 'Keihi',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, Space.xs, Space.m, Space.xs),
        child: Row(
          mainAxisAlignment: m.fromUser ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!m.fromUser) ...[
              ExcludeSemantics(
                  child: Mascot(size: 32, expression: m.problem != null ? MascotExpression.worried : MascotExpression.idle)),
              const SizedBox(width: Space.s),
            ],
            Flexible(child: FadeSwitcher(child: KeyedSubtree(key: ValueKey(m), child: bubble))),
          ],
        ),
      ),
    );
  }
}

/// The question field and Send, lifted above the keyboard.
class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;
  const _InputBar({required this.controller, required this.enabled, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      // The Scaffold doesn't move its bottom bar for the keyboard, so this bar does.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: Theme.of(context).brightness == Brightness.light ? cs.surface : cs.surfaceContainerLow,
        elevation: 0,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.s, Space.s),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 300,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: 'Ask about your receipts',
                    counterText: '',
                    filled: true,
                    fillColor: cs.surfaceContainerHigh,
                    border: OutlineInputBorder(borderRadius: Radii.large, borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: Radii.large, borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: Radii.large, borderSide: BorderSide(color: cs.primary, width: 2)),
                  ),
                ),
              ),
              const SizedBox(width: Space.xs),
              IconButton.filled(
                  tooltip: 'Send', onPressed: enabled ? onSend : null, icon: const Icon(Icons.arrow_upward)),
            ]),
          ),
        ),
      ),
    );
  }
}
