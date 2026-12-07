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
import '../../widgets/coin_pop.dart';
import '../../widgets/daily_chart.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/floating_nav.dart';
import '../../widgets/mascot.dart';
import '../../widgets/month_bar.dart';
import '../../widgets/motion.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/quick_actions.dart';
import '../../widgets/relief_card.dart';
import '../../widgets/section_card.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/system_bars.dart';
import '../../widgets/transaction_tile.dart';
import '../ask/ask_keihi_page.dart';
import '../profile/edit_details_sheet.dart';
import '../scan/review_page.dart';
import 'relief_page.dart';
import 'smart_card_slot.dart';
import 'transactions_page.dart';
import 'year_summary_page.dart';

class LedgerPage extends StatefulWidget {
  final VoidCallback onScan;
  const LedgerPage({super.key, required this.onScan});

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  DateTime _month = monthOf(DateTime.now());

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
                return SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.l),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Mascot(size: 80, expression: MascotExpression.worried),
                        const SizedBox(height: Space.m),
                        Text('Failed to load: ${s.error}', textAlign: TextAlign.center),
                      ]),
                    ),
                  ),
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
                  final name = (p.data?['name'] ?? '') as String;
                  void seeAll() => openPage(context, TransactionsPage(month: _month));
                  return ListView(padding: EdgeInsets.zero, children: [
                    // Header: who, which month, and the month total first.
                    _Hero(children: [
                      _Greeting(name: name, profile: p.data),
                      MonthBar(
                          month: _month,
                          onChanged: (m) => setState(() => _month = m!),
                          foreground: context.brand.onHero),
                      BudgetCard(
                          st: st,
                          budget: budget,
                          trend: MonthTrend.of(all, _month, now),
                          onSetBudget: () => showEditDetails(context, focusBudget: true),
                          onTap: seeAll),
                    ]),
                    // The rest sits on a rounded sheet that overlaps the header.
                    Transform.translate(
                      offset: Offset(0, -Radii.l),
                      child: _Sheet(children: [
                        AskKeihiBar(onTap: () => openPage(context, const AskKeihiPage())),
                        // At most one smart card (budget alert first); nothing when there is none.
                        SmartCardSlot(profile: p.data, all: all),
                        // Shortcuts to four different existing places (Scan is in the navigation already).
                        QuickActions([
                          for (final (to, icon, label) in ledgerQuickActions)
                            QuickAction(icon, label, switch (to) {
                              LedgerDestination.budget => () => showEditDetails(context, focusBudget: true),
                              LedgerDestination.addExpense => () => _addExpense(context),
                              LedgerDestination.taxRelief => () => openPage(context, ReliefPage(year: _month.year)),
                              LedgerDestination.export => () => openPage(context, YearSummaryPage(year: _month.year)),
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
  const _Hero({required this.children});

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

/// Profile photo and "Hi, name". The photo is only a picture: Profile is a tab in the navigation.
class _Greeting extends StatelessWidget {
  final String name;
  final Map<String, dynamic>? profile;
  const _Greeting({required this.name, required this.profile});

  @override
  Widget build(BuildContext context) {
    final onHero = context.brand.onHero;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Row(children: [
        ExcludeSemantics(
          child: Padding(padding: const EdgeInsets.all(Space.xs), child: ProfileAvatar(profile, radius: 22)),
        ),
        const SizedBox(width: Space.s),
        Expanded(
          child: Text(name.isEmpty ? 'Hi there' : 'Hi, $name',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: onHero)),
        ),
        // Keihi's mascot says hi too (decoration only, no tap), and is happy for a moment when a save's coin lands.
        ValueListenableBuilder<bool>(
          valueListenable: CoinPop.celebrating,
          builder: (_, happy, _) =>
              Mascot(size: 40, expression: happy ? MascotExpression.happy : MascotExpression.idle),
        ),
      ]),
    );
  }
}

class _EmptyTxns extends StatelessWidget {
  final VoidCallback onScan;
  const _EmptyTxns({super.key, required this.onScan});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: Center(
          child: Column(children: [
            const Mascot(size: 96, blink: true),
            const SizedBox(height: Space.m),
            Text('No transactions yet', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: Space.xs),
            Text('No receipts yet. Scan your first one!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: Space.m),
            FilledButton.tonalIcon(
                onPressed: onScan, icon: const Icon(Icons.document_scanner), label: const Text('Scan a receipt')),
          ]),
        ),
      );
}
