// Share feedback: one screen, five faces; a face shows the optional comment and Send; a thank-you that closes itself.
import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/motion.dart';
import 'testing_widgets.dart';

/// Builds the quick feedback answers (rating 1 to 5, category key, optional comment of up to 300 characters).
Map<String, dynamic> quickAnswers(int rating, String category, String comment, {String source = 'settings'}) => {
      'rating': rating,
      'category': category,
      if (comment.trim().isNotEmpty) 'comment': comment.trim().length > 300 ? comment.trim().substring(0, 300) : comment.trim(),
      'source': source,
    };

/// A row of five big faces, each at least 60 dp, with a screen-reader label; the chosen face's word shows under it.
class FaceRow extends StatelessWidget {
  final int? value; // 1 to 5
  final List<String> labels;
  final ValueChanged<int> onPick;
  const FaceRow({super.key, required this.value, required this.labels, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < 5; i++)
          Semantics(
            button: true,
            selected: value == i + 1,
            label: labels[i],
            excludeSemantics: true,
            child: IconButton(
              constraints: const BoxConstraints(minWidth: 60, minHeight: 60),
              iconSize: 44,
              style: IconButton.styleFrom(backgroundColor: value == i + 1 ? cs.secondaryContainer : null),
              color: value == i + 1 ? cs.onSecondaryContainer : cs.onSurfaceVariant,
              onPressed: () => onPick(i + 1),
              icon: Icon(kFaces[i]),
            ),
          ),
      ]),
      const SizedBox(height: Space.s),
      ExcludeSemantics(
        child: Text(value == null ? ' ' : labels[value! - 1],
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
      ),
    ]);
  }
}

class QuickFeedbackPage extends StatefulWidget {
  /// How long the thank-you stays before the page closes itself.
  final Duration closeAfter;
  const QuickFeedbackPage({super.key, this.closeAfter = const Duration(seconds: 2)});

  @override
  State<QuickFeedbackPage> createState() => _QuickFeedbackPageState();
}

class _QuickFeedbackPageState extends State<QuickFeedbackPage> {
  int? _rating;
  final _comment = TextEditingController();
  SendOutcome? _sent;
  bool _sending = false;
  Timer? _close;

  @override
  void dispose() {
    _close?.cancel();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    // No topic step: stored as "other" (the scan prompt sends "scanning").
    final o = await UserTesting.instance.submit('quick', quickAnswers(_rating!, 'other', _comment.text));
    if (!mounted) return;
    setState(() => _sent = o);
    _close = Timer(widget.closeAfter, () {
      if (mounted) Navigator.maybePop(context);
    });
  }

  Widget _thanks(TextTheme tt) {
    final o = _sent!;
    return Center(
      key: const ValueKey('thanks'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.l),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const DoneCheck(),
          const SizedBox(height: Space.m),
          Text(UtText.thanksTitle, style: tt.headlineMedium, textAlign: TextAlign.center),
          if (o != SendOutcome.sent && o != SendOutcome.disabled) ...[
            const SizedBox(height: Space.s),
            Text(sendMessage(o), style: tt.bodyLarge, textAlign: TextAlign.center),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: FadeSwitcher(
          child: _sent != null
              ? _thanks(tt)
              : ListView(key: const ValueKey('form'), padding: const EdgeInsets.all(Space.l), children: [
                  Semantics(header: true, child: Text(UtText.quickQuestion, style: tt.headlineSmall, textAlign: TextAlign.center)),
                  const SizedBox(height: Space.l),
                  FaceRow(value: _rating, labels: UtText.quickFaces, onPick: (v) => setState(() => _rating = v)),
                  // The comment and Send appear once a face is picked.
                  // (Reduced animations: it just appears.)
                  _Reveal(
                    child: _rating == null
                        ? const SizedBox(width: double.infinity)
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            const SizedBox(height: Space.l),
                            TextField(
                              controller: _comment,
                              maxLength: 300,
                              minLines: 2,
                              maxLines: 5,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(hintText: UtText.commentHint),
                            ),
                            const SizedBox(height: Space.m),
                            FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                              onPressed: _sending ? null : _send,
                              child: const Text(UtText.send),
                            ),
                            const SizedBox(height: Space.s),
                            Text(UtText.anonymousNote,
                                textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                          ]),
                  ),
                ]),
        ),
      ),
    );
  }
}

/// Grows to fit its child, or changes size at once when animations are reduced.
class _Reveal extends StatelessWidget {
  final Widget child;
  const _Reveal({required this.child});

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(duration: Motion.medium, curve: Motion.curve, alignment: Alignment.topCenter, child: child);
}
