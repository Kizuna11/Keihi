// A friendly empty state: a mascot expression, one line and at most one action button.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'mascot.dart';

/// The app's empty states in one place, so they read the same everywhere.
enum EmptyKind {
  noReceipts(MascotExpression.idle, 'No receipts yet. Scan your first one!'),
  noResults(MascotExpression.sleepy, 'Nothing matches these filters.'),
  noLearnedStores(MascotExpression.sleepy, 'Nothing learned yet. Scan and save a receipt to start.'),
  noInsights(MascotExpression.reading, 'No insights yet. Keihi will have some once it can look at the month.'),
  offline(MascotExpression.worried, "Can't reach your data right now. Check your connection.");

  final MascotExpression mood;
  final String line;
  const EmptyKind(this.mood, this.line);
}

/// [kind]'s mascot and line (or [message] instead of the line), and an optional button ([actionLabel],
/// [onAction]). [compact] is the smaller version inside a card.
class EmptyState extends StatelessWidget {
  final EmptyKind kind;
  final String? message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final bool compact;
  const EmptyState(this.kind,
      {super.key, this.message, this.actionLabel, this.actionIcon, this.onAction, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final label = actionLabel;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? Space.s : Space.l, horizontal: Space.m),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Mascot(size: compact ? 56 : 88, expression: kind.mood, blink: kind == EmptyKind.noReceipts),
          const SizedBox(height: Space.m),
          Semantics(
            liveRegion: kind == EmptyKind.offline,
            child: Text(message ?? kind.line,
                textAlign: TextAlign.center,
                style: (compact ? tt.bodyMedium : tt.bodyLarge)?.copyWith(color: cs.onSurfaceVariant)),
          ),
          if (label != null && onAction != null) ...[
            const SizedBox(height: Space.m),
            FilledButton.tonalIcon(
                onPressed: onAction, icon: Icon(actionIcon ?? Icons.arrow_forward), label: Text(label)),
          ],
        ]),
      ),
    );
  }
}
