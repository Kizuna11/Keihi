// UC02: Financial ledger dashboard: month total, budget, stats, categories, tax relief and recent transactions.
import 'package:flutter/material.dart';
import '../../models/month_stats.dart';
import '../../models/month_trend.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ask_keihi_bar.dart';
import '../../widgets/budget_card.dart';
import '../../widgets/category_card.dart';
import '../../widgets/compact_total_bar.dart';
import '../../widgets/daily_chart.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/floating_nav.dart';
import '../../widgets/home_greeting.dart';
import '../../widgets/month_bar.dart';
import '../../widgets/motion.dart';
import '../../widgets/quick_actions.dart';
import '../../widgets/relief_card.dart';
import '../../widgets/section_card.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/system_bars.dart';
import '../../widgets/transaction_tile.dart';
import '../ask/ask_keihi_page.dart';
import '../converter/converter_page.dart';
import '../profile/budgets_page.dart';
import '../profile/edit_details_sheet.dart';
import '../scan/review_page.dart';
import 'relief_page.dart';
import 'smart_card_slot.dart';
import 'transactions_page.dart';
import 'year_summary_page.dart';
import '../testing/quick_feedback_page.dart';
import '../../widgets/empty_state.dart';

/// The page a quick tile (or the Ask Keihi bar) opens; null for Add expense, which is a sheet on the Ledger. Feedback
/// opens the same Share feedback screen as Settings > Help improve Keihi.
Widget? ledgerPageFor(LedgerDestination to, int year) => switch (to) {
      LedgerDestination.currency => const ConverterPage(),
      LedgerDestination.addExpense => null,
      LedgerDestination.taxRelief => ReliefPage(year: year),
      LedgerDestination.feedback => const QuickFeedbackPage(),
      LedgerDestination.export => YearSummaryPage(year: year),
      LedgerDestination.askKeihi => const AskKeihiPage(),
    };

class LedgerPage extends StatefulWidget {
  final VoidCallback onScan;
  const LedgerPage({super.key, required this.onScan});

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  DateTime _month = monthOf(DateTime.now());

  // The big header collapses into the compact bar once it has scrolled away (see CompactTotalBar).
  final _scroll = ScrollController();
  final _heroKey = GlobalKey();
  final _collapsed = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    final hero = _heroKey.currentContext?.size?.height;
    if (hero == null || !_scroll.hasClients) return;
    final bar = CompactTotalBar.height + MediaQuery.paddingOf(context).top;
    _collapsed.value = _scroll.offset > hero - bar - Radii.l;
  }

  void _toTop() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: Motion.medium, curve: Motion.curve);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  static void _addExpense(BuildContext context) =>
      showKeihiSheet<void>(context, tall: true, builder: (_) => const ReviewPage.manual());

  @override
  Widget build(BuildContext context) {
    return SystemBars(
      // The header runs under the status bar, so its icons follow the header's colour.
      over: context.brand.hero.first,
      // UC07 (manual entry) is the Add expense quick tile below. There is no floating Add expense button: this
      // Scaffold placed it at the bottom right without knowing about the floating navigation, so it sat behind
      // the pill and only its end showed.
      child: Scaffold(
        body: StreamBuilder<Map<String, dynamic>>(
          stream: Repo.profile(),
          builder: (c, p) => StreamBuilder<List<Txn>>(
            stream: Repo.txns(),
            builder: (c, s) {
              if (s.hasError) {
                // Rebuilding subscribes to the streams again.
                return SafeArea(
                  child: EmptyState(EmptyKind.offline,
                      actionLabel: 'Try again', actionIcon: Icons.refresh, onAction: () => setState(() {})),
                );
              }
              // First load: the Ledger's shape with a gentle pulse, then a cross-fade to the real numbers.
              return SkeletonSwitcher(
                loading: !s.hasData,
                skeleton: const LedgerSkeleton(),
                builder: (context) {
                  final all = s.data!;
                  final now = DateTime.now();
                  final st = MonthStats(all, _month, now);
                  // The sparkline ends today, or on the last day of a past month.
                  final sparkEnd = st.isCurrent ? now : DateTime(_month.year, _month.month + 1, 0);
                  final budget = ((p.data?['monthlyBudget']) as num?)?.toDouble() ?? 0;
                  void seeAll() => openPage(context, TransactionsPage(month: _month));
                  return Stack(children: [
                    ListView(controller: _scroll, padding: EdgeInsets.zero, children: [
                    // Header: who, which month, and the month total first.
                    _Hero(key: _heroKey, children: [
                      HomeGreeting(
                          profile: p.data,
                          all: all,
                          budget: budget,
                          foreground: context.brand.onHero,
                          mutedForeground: context.brand.onHeroMuted),
                      MonthBar(
                          month: _month,
                          onChanged: (m) => setState(() => _month = m!),
                          foreground: context.brand.onHero),
                      BudgetCard(
                          st: st,
                          budget: budget,
                          trend: MonthTrend.of(all, _month, now),
                          onSetBudget: () => showEditDetails(context, focusBudget: true),
                          onBudget: () => openPage(context, const BudgetsPage()),
                          onTap: seeAll),
                    ]),
                    // The rest sits on a rounded sheet that overlaps the header.
                    Transform.translate(
                      offset: Offset(0, -Radii.l),
                      child: _Sheet(children: [
                        AskKeihiBar(onTap: () => openPage(context, ledgerPageFor(LedgerDestination.askKeihi, _month.year)!)),
                        // At most one smart card (budget alert first); nothing when there is none.
                        SmartCardSlot(profile: p.data, all: all),
                        // Shortcuts to four different existing places (Scan is in the navigation already).
                        QuickActions([
                          for (final (to, icon, label) in ledgerQuickActions)
                            QuickAction(icon, label, switch (ledgerPageFor(to, _month.year)) {
                              final page? => () => openPage(context, page),
                              null => () => _addExpense(context),
                            }),
                        ]),
                        const SizedBox(height: Space.s),
                        StatGrid(st, spark: dailyTotals(all, sparkEnd)),
                        SectionCard(
                          title: st.isCurrent ? 'Recent transactions' : 'Transactions in ${monthNames[_month.month - 1]}',
                          trailing: st.count > 0 ? TextButton(onPressed: seeAll, child: const Text('See all')) : null,
                          // Fades between empty, nothing this month and the list; the rows come in one after another.
                          child: FadeSwitcher(
                            child: all.isEmpty
                                ? _EmptyTxns(key: const ValueKey('empty'), onScan: widget.onScan)
                                : st.txns.isEmpty
                                    ? Padding(
                                        key: const ValueKey('none'),
                                        padding: const EdgeInsets.symmetric(vertical: Space.s),
                                        child: Text('No transactions in ${monthLabel(_month)}.',
                                            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
                                    : StaggerScope(
                                        key: ValueKey(_month),
                                        child: Column(children: [
                                          for (final (i, t) in st.txns.take(5).indexed)
                                            Stagger(index: i, child: TransactionTile(t)),
                                        ])),
                          ),
                        ),
                        if (st.total > 0) DailyChart(st),
                        if (st.total > 0) CategoryCard(st),
                        ReliefCard(all: all, year: _month.year),
                      ]),
                    ),
                  ]),
                    // The total and a small ring stay in view once the header has scrolled away.
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _collapsed,
                        builder: (c, collapsed, _) =>
                            CompactTotalBar(st: st, budget: budget, visible: collapsed, onTap: _toTop),
                      ),
                    ),
                  ]);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The brand gradient behind the greeting, month picker and month total. It starts under the status bar.
class _Hero extends StatelessWidget {
  final List<Widget> children;
  const _Hero({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            Space.s, MediaQuery.paddingOf(context).top + Space.s, Space.s, Space.l + Radii.l),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}

/// Rounded surface holding the stats, transactions and charts. The bottom padding keeps the last card clear of
/// the floating navigation (navBottomInset).
class _Sheet extends StatelessWidget {
  final List<Widget> children;
  const _Sheet({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: Radii.sheetTop),
        padding: EdgeInsets.only(top: Space.l, bottom: navBottomInset(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _EmptyTxns extends StatelessWidget {
  final VoidCallback onScan;
  const _EmptyTxns({super.key, required this.onScan});

  @override
  Widget build(BuildContext context) => EmptyState(EmptyKind.noReceipts,
      actionLabel: 'Scan a receipt', actionIcon: Icons.document_scanner, onAction: onScan);
}
