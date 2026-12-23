// Quick feedback: one face (1 to 5), what it is about, an optional comment, Send, then a thank-you.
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

/// A row of five faces, each at least 56 dp, with a screen-reader label; the chosen face's word shows under it.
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
              constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
              iconSize: 36,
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
  const QuickFeedbackPage({super.key});

  @override
  State<QuickFeedbackPage> createState() => _QuickFeedbackPageState();
}

class _QuickFeedbackPageState extends State<QuickFeedbackPage> {
  int? _rating;
  String _category = UtText.quickCategories.last.$1; // Other
  final _comment = TextEditingController();
  SendOutcome? _sent;
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final o = await UserTesting.instance.submit('quick', quickAnswers(_rating!, _category, _comment.text));
    if (mounted) setState(() => _sent = o);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(UtText.quickTitle)),
      body: SafeArea(
        top: false,
        child: FadeSwitcher(
          child: _sent != null
              ? ThanksView(key: const ValueKey('thanks'), outcome: _sent!, onDone: () => Navigator.pop(context))
              : ListView(key: const ValueKey('form'), padding: const EdgeInsets.all(Space.l), children: [
                  Semantics(header: true, child: Text(UtText.quickQuestion, style: tt.headlineSmall)),
                  const SizedBox(height: Space.l),
                  FaceRow(value: _rating, labels: UtText.quickFaces, onPick: (v) => setState(() => _rating = v)),
                  const SizedBox(height: Space.l),
                  Semantics(header: true, child: Text(UtText.quickAbout, style: tt.titleMedium)),
                  const SizedBox(height: Space.s),
                  Wrap(spacing: Space.s, runSpacing: Space.s, children: [
                    for (final (key, label) in UtText.quickCategories)
                      ChoiceChip(
                        label: Text(label),
                        selected: _category == key,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onSelected: (_) => setState(() => _category = key),
                      ),
                  ]),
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
                    onPressed: _sending || _rating == null ? null : _send, // a face first
                    child: const Text(UtText.send),
                  ),
                ]),
        ),
      ),
    );
  }
}
