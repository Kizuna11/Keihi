// The one smart card on the Ledger: the most important of a budget alert, a recurring bill suggestion or the monthly insight.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'mascot.dart';

/// A soft card with the mascot, a title, a line of text and up to two actions.
class SmartCard extends StatelessWidget {
  final MascotExpression mood;
  final String title;
  final String? body;
  final Widget? extra; // e.g. a progress bar
  final List<Widget> actions;
  final VoidCallback? onClose;
  const SmartCard(
      {super.key, this.mood = MascotExpression.idle, required this.title, this.body, this.extra, this.actions = const [], this.onClose});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.xs, Space.s),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Mascot(size: 40, expression: mood),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: tt.titleSmall?.copyWith(color: cs.onSecondaryContainer)),
                if (body != null) ...[
                  const SizedBox(height: Space.xs),
                  Text(body!, style: money(tt.bodyMedium)?.copyWith(color: cs.onSecondaryContainer)),
                ],
                if (extra != null) ...[const SizedBox(height: Space.s), extra!],
              ]),
            ),
            if (onClose != null)
              IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: Icon(Icons.close, color: cs.onSecondaryContainer)),
          ]),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs, right: Space.s),
              child: Wrap(alignment: WrapAlignment.end, spacing: Space.s, runSpacing: Space.xs, children: actions),
            ),
        ]),
      ),
    );
  }
}
