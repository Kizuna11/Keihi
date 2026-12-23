// Keihi recap: a full-screen story of one month (7 pages) with segmented progress, tap to move, hold to pause, auto-advance and a close button.
import 'package:flutter/material.dart';
import '../../models/budgets.dart' show monthKey;
import '../../models/recap.dart';
import '../../models/txn.dart';
import '../../services/insights.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/category_style.dart';
import '../../widgets/mascot.dart';

/// Opens the recap of [month], or does nothing when the month has no receipts.
Future<void> openRecap(BuildContext context, List<Txn> all, DateTime month, {double budget = 0}) async {
  final data = RecapData.of(all, month, DateTime.now(), budget: budget);
  if (data == null) return;
  // Only the cached insight text (no AI call); shown on the last page when it still fits the numbers.
  final stats = MonthInsightStats.of(all, month, DateTime.now());
  Future<String?> sentence() async {
    try {
      final c = CachedInsight.fromMap(await Repo.readInsight(monthKey(month)));
      return c != null && c.statsKey == stats.key && c.sentences.isNotEmpty ? c.sentences.first : null;
    } catch (_) {
      return null;
    }
  }

  await Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium,
    pageBuilder: (_, _, _) => RecapPage(data: data, aiSentence: sentence()),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ));
}

/// The pages, in order.
enum RecapPageKind { intro, total, category, days, store, relief, closing }

class RecapPage extends StatefulWidget {
  final RecapData data;
  final Future<String?>? aiSentence;
  const RecapPage({super.key, required this.data, this.aiSentence});

  /// Each page shows this long before the next one (unless paused, or animations are reduced).
  static const pageTime = Duration(seconds: 5);

  @override
  State<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends State<RecapPage> with SingleTickerProviderStateMixin {
  late final _timer = AnimationController(vsync: this, duration: RecapPage.pageTime)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });
  int _index = 0;
  bool _paused = false;
  String? _sentence;

  static const _pages = RecapPageKind.values;

  /// No auto-advance with reduce animations or a screen reader: the reader moves on with a tap.
  bool get _auto => !MediaQuery.disableAnimationsOf(context) && !MediaQuery.accessibleNavigationOf(context);

  @override
  void initState() {
    super.initState();
    widget.aiSentence?.then((s) {
      if (mounted && s != null) setState(() => _sentence = s);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _restart() {
    _timer.stop();
    _timer.value = 0;
    if (_auto && !_paused && _index < _pages.length - 1) _timer.forward();
  }

  void _go(int i) {
    if (i < 0 || i >= _pages.length) return;
    setState(() => _index = i);
    _restart();
  }

  void _next() => _go(_index + 1);
  void _previous() => _go(_index - 1);

  void _pause(bool p) {
    _paused = p;
    if (p) {
      _timer.stop();
    } else if (_auto && _index < _pages.length - 1) {
      _timer.forward();
    }
  }

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  bool get _heroPage => switch (_pages[_index]) {
        RecapPageKind.intro || RecapPageKind.total || RecapPageKind.closing => true,
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final cs = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final fg = _heroPage ? brand.onHero : cs.onSurface;
    final kind = _pages[_index];
    final bg = switch (kind) {
      RecapPageKind.category when widget.data.topCategory != null =>
        BoxDecoration(color: accentTint(categoryColorOf(context, widget.data.topCategory!.category), cs.surface, 0.18)),
      _ when _heroPage =>
        BoxDecoration(gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft, end: Alignment.bottomRight)),
      _ => BoxDecoration(color: cs.surface),
    };
    return Scaffold(
      body: AnimatedContainer(
        duration: reduce ? Duration.zero : Motion.medium,
        decoration: bg,
        child: SafeArea(
          child: Column(children: [
            // Segmented progress and the close button.
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.xs, 0),
              child: Row(children: [
                Expanded(
                  child: ExcludeSemantics(
                    child: AnimatedBuilder(
                      animation: _timer,
                      builder: (c, _) => Row(children: [
                        for (var i = 0; i < _pages.length; i++) ...[
                          if (i > 0) const SizedBox(width: Space.xs),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: i < _index ? 1 : (i == _index ? (_auto ? _timer.value : 1) : 0),
                                minHeight: 3,
                                color: fg,
                                backgroundColor: fg.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close recap',
                  icon: Icon(Icons.close, color: fg),
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
            ),
            Expanded(
              child: Stack(children: [
                // The page: tap the left third to go back, the rest to go on; press and hold to pause.
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final w = context.size?.width ?? 1;
                      d.localPosition.dx < w / 3 ? _previous() : _next();
                    },
                    onLongPressStart: (_) => _pause(true),
                    onLongPressEnd: (_) => _pause(false),
                    child: Semantics(
                      label: 'Page ${_index + 1} of ${_pages.length}',
                      onTap: _next,
                      onTapHint: 'next page',
                      child: AnimatedSwitcher(
                        duration: reduce ? Duration.zero : Motion.medium,
                        transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                                position: a.drive(Tween(begin: const Offset(0.06, 0), end: Offset.zero)), child: c)),
                        child: KeyedSubtree(
                          key: ValueKey(kind),
                          child: RecapPageView(kind: kind, data: widget.data, foreground: fg, aiSentence: _sentence),
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            // Back and next for screen readers and anyone who prefers buttons; Done on the last page.
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
              child: Row(children: [
                IconButton(
                  tooltip: 'Previous page',
                  onPressed: _index == 0 ? null : _previous,
                  icon: Icon(Icons.chevron_left, color: fg),
                ),
                const Spacer(),
                if (kind == RecapPageKind.closing)
                  // The page's text colour as the fill: the brand yellow would vanish on the yellow header gradient.
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: fg, foregroundColor: _heroPage ? brand.hero.first : cs.surface),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'))
                else
                  IconButton(tooltip: 'Next page', onPressed: _next, icon: Icon(Icons.chevron_right, color: fg)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One page's content, centred: a picture, a small heading, the big number and a line or two.
class RecapPageView extends StatelessWidget {
  final RecapPageKind kind;
  final RecapData data;
  final Color foreground;
  final String? aiSentence;
  const RecapPageView({super.key, required this.kind, required this.data, required this.foreground, this.aiSentence});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final d = data;
    final mon = shortMonthName(d.month.month);
    final heading = tt.titleMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700);
    final big = tt.displaySmall?.copyWith(color: foreground);
    final line = tt.bodyLarge?.copyWith(color: foreground);
    Widget amount(double v) =>
        FittedBox(fit: BoxFit.scaleDown, child: AmountText(v, style: big, weight: FontWeight.w800, textAlign: TextAlign.center));
    Widget text(String s, [TextStyle? style]) => Text(s, textAlign: TextAlign.center, style: style ?? line);
    final List<Widget> children = switch (kind) {
      RecapPageKind.intro => [
          const Mascot(size: 120, expression: MascotExpression.happy),
          const SizedBox(height: Space.l),
          text('Your ${monthLabel(d.month)}', big),
          const SizedBox(height: Space.s),
          text('${plural(d.count, 'receipt')}, in a few taps. Ready?'),
        ],
      RecapPageKind.total => [
          text('You spent', heading),
          const SizedBox(height: Space.s),
          amount(d.total),
          const SizedBox(height: Space.m),
          if (d.trend case final tr?) text('${tr.label[0].toUpperCase()}${tr.label.substring(1)}'),
          if (d.hasBudget) ...[
            const SizedBox(height: Space.s),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(d.underBudget ? Icons.check_circle_outline : Icons.info_outline, color: foreground),
              const SizedBox(width: Space.s),
              Flexible(child: text(d.budgetLine)),
            ]),
          ],
        ],
      RecapPageKind.category => d.topCategory == null
          ? [text('No category stood out this month.', heading)]
          : [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 48,
                  backgroundColor: categoryColorOf(context, d.topCategory!.category),
                  child: Icon(categoryIcon(d.topCategory!.category), size: 48, color: Theme.of(context).colorScheme.surface),
                ),
              ),
              const SizedBox(height: Space.l),
              text('Top category', heading),
              text(d.topCategory!.category, big),
              const SizedBox(height: Space.s),
              text('${d.topCategory!.percent}% of your spending, ${formatMoney(d.topCategory!.amount)}', money(line)),
            ],
      RecapPageKind.days => [
          Icon(Icons.calendar_month_outlined, size: 56, color: foreground),
          const SizedBox(height: Space.l),
          if (d.busiestDay case final b?) ...[
            text('Busiest day', heading),
            text('${b.day} $mon', big),
            text(formatMoney(b.amount), money(line)),
          ],
          if (d.cheapestDay case final c?) ...[
            const SizedBox(height: Space.l),
            text('Lightest day', heading),
            text('${c.day} $mon · ${formatMoney(c.amount)}', money(line)),
          ],
        ],
      RecapPageKind.store => d.topStore == null
          ? [text('No store stood out this month.', heading)]
          : [
              Icon(Icons.storefront_outlined, size: 56, color: foreground),
              const SizedBox(height: Space.l),
              text('Top store', heading),
              text(d.topStore!.store, tt.headlineMedium?.copyWith(color: foreground, fontWeight: FontWeight.w800)),
              const SizedBox(height: Space.s),
              text('${formatMoney(d.topStore!.amount)} over ${plural(d.topStore!.visits, 'visit')}', money(line)),
            ],
      RecapPageKind.relief => d.reliefItems == 0
          ? [
              Icon(Icons.account_balance_rounded, size: 56, color: foreground),
              const SizedBox(height: Space.l),
              text('No tax relief items this month', heading),
              text('Keihi tags books, sports gear and more as you scan.'),
            ]
          : [
              Icon(Icons.account_balance_rounded, size: 56, color: foreground),
              const SizedBox(height: Space.l),
              text('Tax relief items found', heading),
              text('${d.reliefItems}', big),
              text('worth ${formatMoney(d.reliefTotal)}', money(line)),
            ],
      RecapPageKind.closing => [
          // Happy under budget (or with no budget); supportive, not worried, when over.
          Mascot(size: 120, expression: d.underBudget ? MascotExpression.happy : MascotExpression.wink),
          const SizedBox(height: Space.l),
          text(d.underBudget ? 'Nicely done!' : 'Next month is a fresh start', big),
          const SizedBox(height: Space.s),
          text(d.underBudget
              ? (d.hasBudget ? 'You stayed within your budget in $mon.' : 'Every receipt you scanned is counted.')
              : 'You went a little over in $mon. Keihi will help you keep an eye on it.'),
          if (aiSentence case final s?) ...[
            const SizedBox(height: Space.m),
            text(s, line?.copyWith(fontStyle: FontStyle.italic)),
          ],
        ],
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
