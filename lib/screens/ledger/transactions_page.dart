// Transactions page: the ledger filtered by month (or all time), category and the needs-review / tax relief
// chips, with the filter's total.
import 'package:flutter/material.dart';
import '../../models/day_groups.dart';
import '../../models/month_stats.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../services/txn_filters.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/month_bar.dart';
import '../../widgets/motion.dart';
import '../../widgets/transaction_tile.dart';
import 'insight_card.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/skeleton.dart';

/// Transactions filtered by month (or all time) and category, with the total for the filter at the top.
class TransactionsPage extends StatefulWidget {
  final DateTime? month; // null = all time
  const TransactionsPage({super.key, this.month});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  late DateTime? _month = widget.month;
  String? _category; // null = all categories
  bool _reviewOnly = false; // UC07 (needs review): only transactions saved with "Save and check later"
  bool _reliefOnly = false; // only transactions with at least one tax relief item
  bool _warrantyOnly = false; // only transactions with an active warranty or return period
  bool get _filtered => _category != null || _reviewOnly || _reliefOnly || _warrantyOnly;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      body: StreamBuilder<List<Txn>>(
        stream: Repo.txns(),
        builder: (c, s) {
          // Loading fades into the list (both are FadeSwitchers here, with different keys).
          if (s.hasError) {
            return FadeSwitcher(
                child: EmptyState(EmptyKind.offline,
                    key: const ValueKey('offline'),
                    actionLabel: 'Try again',
                    actionIcon: Icons.refresh,
                    onAction: () => setState(() {})));
          }
          if (!s.hasData) {
            return const FadeSwitcher(child: ListSkeleton(key: ValueKey('loading'), card: true));
          }
          final m = _month;
          final inPeriod = m == null ? s.data! : s.data!.where((t) => isInMonth(t, m)).toList();
          final categories = {for (final t in inPeriod) t.category}.toList()..sort();
          final toReview = needingReview(inPeriod);
          final byCategory = _category == null ? inPeriod : inPeriod.where((t) => t.category == _category).toList();
          final reviewed = _reviewOnly ? needingReview(byCategory) : byCategory;
          // The total card below adds up exactly this list, so its totals follow every filter.
          final withTags = _reliefOnly ? withRelief(reviewed) : reviewed;
          final now = DateTime.now();
          final list = _warrantyOnly ? withWarranty(withTags, now) : withTags;
          final anyRelief = inPeriod.any(hasRelief);
          final anyWarranty = inPeriod.any((t) => t.warrantyActive(now));
          return FadeSwitcher(
            child: ListView(
              key: const ValueKey('content'),
              padding: EdgeInsets.only(bottom: Space.l + MediaQuery.paddingOf(context).bottom),
              children: [
                MonthBar(
                    month: m,
                    allowAll: true,
                    onChanged: (v) => setState(() {
                          _month = v;
                          _category = null;
                        })),
                _TotalCard(list: list, category: _category),
                // The month view's insight (Dart stats, and the AI's words when available).
                if (m != null && inPeriod.isNotEmpty) InsightSection(all: s.data!, month: m),
                if (toReview.isNotEmpty || _reviewOnly || anyRelief || _reliefOnly || anyWarranty || _warrantyOnly)
                  _ExtraFilters(chips: [
                    if (toReview.isNotEmpty || _reviewOnly)
                      FilterChip(
                        avatar: const Icon(Icons.flag_outlined, size: 18),
                        label: Text('Needs review (${toReview.length})'),
                        selected: _reviewOnly,
                        onSelected: (v) => setState(() => _reviewOnly = v),
                      ),
                    if (anyRelief || _reliefOnly)
                      FilterChip(
                        avatar: const Icon(Icons.volunteer_activism_outlined, size: 18),
                        label: const Text('Tax relief'),
                        selected: _reliefOnly,
                        onSelected: (v) => setState(() => _reliefOnly = v),
                      ),
                    if (anyWarranty || _warrantyOnly)
                      FilterChip(
                        avatar: const Icon(Icons.verified_user_outlined, size: 18),
                        label: const Text('Warranty'),
                        selected: _warrantyOnly,
                        onSelected: (v) => setState(() => _warrantyOnly = v),
                      ),
                  ]),
                if (categories.length > 1)
                  _CategoryFilter(
                      categories: categories, selected: _category, onSelected: (k) => setState(() => _category = k)),
                FadeSwitcher(
                  child: list.isEmpty
                      // A filter that hides everything offers to clear it; an empty period just says so.
                      ? (_filtered
                          ? EmptyState(EmptyKind.noResults,
                              key: const ValueKey('no-results'),
                              actionLabel: 'Clear filters',
                              actionIcon: Icons.filter_alt_off_outlined,
                              onAction: () => setState(() {
                                    _category = null;
                                    _reviewOnly = _reliefOnly = _warrantyOnly = false;
                                  }))
                          : EmptyState(EmptyKind.noReceipts,
                              key: const ValueKey('empty'),
                              message: 'No transactions in ${m == null ? 'your ledger' : monthLabel(m)}.'))
                      : Padding(
                          key: const ValueKey('list'),
                          padding: const EdgeInsets.symmetric(horizontal: Space.m),
                          // Under day headers with each day's total. The first rows come in one after another, again
                          // for each month.
                          child: StaggerScope(
                            key: ValueKey(m),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              for (final (i, row) in _dayRows(list, now).indexed)
                                Stagger(
                                    index: i,
                                    child: switch (row) {
                                      final DayGroup g => DayHeader(g),
                                      final Txn t => TransactionTile(t),
                                      _ => const SizedBox.shrink(),
                                    }),
                            ]),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The list as rows: each day's header (a DayGroup) followed by its transactions.
List<Object> _dayRows(List<Txn> list, DateTime now) => [
      for (final g in groupByDay(list, now)) ...[g, ...g.txns],
    ];

/// "Today", "Yesterday" or the date, with that day's total on the right. A heading for screen readers.
class DayHeader extends StatelessWidget {
  final DayGroup group;
  const DayHeader(this.group, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final style = tt.labelLarge?.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700);
    return Semantics(
      header: true,
      label: '${group.label}, ${plural(group.txns.length, 'receipt')}, ${formatMoney(group.total)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: Space.m, bottom: Space.xs),
        child: Row(children: [
          Expanded(child: Text(group.label, style: style)),
          const SizedBox(width: Space.s),
          AmountText(group.total, style: style),
        ]),
      ),
    );
  }
}

/// Total spent (and tax relief items) for the transactions currently shown.
class _TotalCard extends StatelessWidget {
  final List<Txn> list;
  final String? category; // null = all categories
  const _TotalCard({required this.list, required this.category});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final brand = context.brand;
    final total = list.fold<double>(0, (a, t) => a + t.amount);
    final relief = list.fold<double>(0, (a, t) => a + t.reliefTotal);
    // Same colours as the Ledger's header, so a total always looks the same.
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(
        borderRadius: Radii.medium,
        gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(category == null ? 'Total spent' : 'Total spent on $category',
                style: tt.titleSmall?.copyWith(color: brand.onHero)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AmountText(total, style: tt.headlineLarge?.copyWith(color: brand.heroNumber)),
            ),
            Text(
                '${plural(list.length, 'receipt')}'
                '${relief > 0 ? ' • ${formatMoney(relief)} tax relief items' : ''}',
                style: money(tt.bodyMedium)?.copyWith(color: brand.onHero)),
          ]),
        ),
        Icon(Icons.account_balance_wallet_outlined, size: 36, color: brand.onHero),
      ]),
    );
  }
}

/// Horizontal row of category chips, starting with "All".
class _CategoryFilter extends StatelessWidget {
  final List<String> categories;
  final String? selected; // null = all
  final ValueChanged<String?> onSelected;
  const _CategoryFilter({required this.categories, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
        child: Row(children: [
          for (final k in [null, ...categories])
            Padding(
              padding: const EdgeInsets.only(right: Space.s),
              child: ChoiceChip(
                avatar: k == null ? null : CategoryIcon(k),
                label: Text(k ?? 'All'),
                selected: selected == k,
                onSelected: (_) => onSelected(k),
              ),
            ),
        ]),
      );
}

/// A row of on/off filter chips (needs review, tax relief) above the category chips.
class _ExtraFilters extends StatelessWidget {
  final List<Widget> chips;
  const _ExtraFilters({required this.chips});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
        child: Row(children: [
          for (final c in chips) Padding(padding: const EdgeInsets.only(right: Space.s), child: c),
        ]),
      );
}
