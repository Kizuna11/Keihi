// The monthly insight: the home smart card and the Insights section of the month view. Shows the Dart stats at once, the AI text when it arrives.
import 'package:flutter/material.dart';
import '../../models/budgets.dart' show monthKey;
import '../../models/txn.dart';
import '../../services/insights.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/mascot.dart';
import '../../widgets/motion.dart';
import '../../widgets/section_card.dart';
import '../../widgets/smart_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/skeleton.dart';

/// One load per account, month and set of numbers in this app session, so rebuilds never ask the AI again.
final _memo = <String, Future<MonthInsight>>{};

Future<MonthInsight> insightFor(List<Txn> all, DateTime month) {
  final stats = MonthInsightStats.of(all, month, DateTime.now());
  final key = '${Repo.uid}|${monthKey(month)}|${stats.key}';
  return _memo.putIfAbsent(
      key,
      () => loadInsight(all, month,
          read: () => Repo.readInsight(monthKey(month)), write: (m) => Repo.writeInsight(monthKey(month), m)));
}

/// The text of an insight: the AI's sentences and suggestion, or the plain facts without them.
class InsightText extends StatelessWidget {
  final MonthInsight insight;
  final Color? color;
  const InsightText(this.insight, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final lines = insight.hasText ? insight.sentences : insight.stats.facts;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.xs),
          child: Text(l, style: money(tt.bodyMedium)?.copyWith(color: color)),
        ),
      if (insight.suggestion.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: Space.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lightbulb_outline, size: 18, color: color),
            const SizedBox(width: Space.xs),
            Expanded(child: Text(insight.suggestion, style: tt.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600))),
          ]),
        ),
      if (!insight.hasText)
        Text("AI text isn't available right now; these are your numbers.",
            style: tt.bodySmall?.copyWith(color: (color ?? Theme.of(context).colorScheme.onSurfaceVariant).withValues(alpha: 0.8))),
    ]);
  }
}

/// The home smart card for this month (lowest priority). [load] is [insightFor] in the app.
class InsightSmartCard extends StatelessWidget {
  final List<Txn> all;
  final DateTime month;
  final VoidCallback onOpen, onClose;
  final Future<MonthInsight> Function(List<Txn>, DateTime) load;
  const InsightSmartCard(
      {super.key, required this.all, required this.month, required this.onOpen, required this.onClose, this.load = insightFor});

  @override
  Widget build(BuildContext context) => FutureBuilder<MonthInsight>(
        future: load(all, month),
        builder: (c, s) {
          final cs = Theme.of(context).colorScheme;
          final insight = s.data ?? MonthInsight(MonthInsightStats.of(all, month, DateTime.now()));
          return SmartCard(
            mood: MascotExpression.happy,
            title: 'Your ${monthNames[month.month - 1]} so far',
            extra: FadeSwitcher(
              child: KeyedSubtree(
                key: ValueKey(s.hasData),
                child: s.hasData
                    ? InsightText(insight, color: cs.onSecondaryContainer)
                    : Text(insight.stats.facts.first, style: money(Theme.of(context).textTheme.bodyMedium)),
              ),
            ),
            onClose: onClose,
            actions: [FilledButton.tonal(onPressed: onOpen, child: const Text('See the month'))],
          );
        },
      );
}

/// The Insights section of the month view (Transactions for one month).
class InsightSection extends StatelessWidget {
  final List<Txn> all;
  final DateTime month;
  final Future<MonthInsight> Function(List<Txn>, DateTime) load;
  const InsightSection({super.key, required this.all, required this.month, this.load = insightFor});

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Insights',
        child: FutureBuilder<MonthInsight>(
          future: load(all, month),
          builder: (c, s) => FadeSwitcher(
            child: KeyedSubtree(
              key: ValueKey((s.hasData, s.hasError)),
              child: s.hasData
                  ? InsightText(s.data!)
                  : s.hasError
                      ? const EmptyState(EmptyKind.noInsights, compact: true)
                      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Mascot(size: 32, expression: MascotExpression.reading),
                          const SizedBox(width: Space.s),
                          Expanded(
                            child: Semantics(
                                label: 'Looking at ${monthLabel(month)}', child: const LinesSkeleton()),
                          ),
                        ]),
            ),
          ),
        ),
      );
}
