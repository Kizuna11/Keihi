// The monthly recap's numbers (all from Dart, no AI) and when a recap is offered: the home card's window and the months the Profile list offers.
import '../services/insights.dart';
import '../utils/format.dart';
import 'budget_status.dart';
import 'month_stats.dart';
import 'month_trend.dart';
import 'txn.dart';

/// A month needs at least this many receipts for a recap.
const kRecapMinReceipts = 3;

/// Everything the recap pages show for [month].
class RecapData {
  final DateTime month;
  final int count;
  final double total, budget;
  final MonthTrend? trend;
  final ({String category, double amount, int percent})? topCategory;
  final ({int day, double amount})? busiestDay, cheapestDay;
  final ({String store, double amount, int visits})? topStore;
  final int reliefItems;
  final double reliefTotal;

  const RecapData({
    required this.month,
    required this.count,
    required this.total,
    required this.budget,
    this.trend,
    this.topCategory,
    this.busiestDay,
    this.cheapestDay,
    this.topStore,
    this.reliefItems = 0,
    this.reliefTotal = 0,
  });

  /// null when [month] has no receipts (a recap is never shown for an empty month).
  static RecapData? of(List<Txn> all, DateTime month, DateTime now, {double budget = 0}) {
    final st = MonthStats(all, month, now);
    if (st.count == 0) return null;
    final ins = MonthInsightStats.of(all, month, now); // the insights helper: top category and the rest
    final top = ins.topCategory;
    // Days with spending: the busiest and the cheapest (the lowest day that had any spending).
    ({int day, double amount})? busiest, cheapest;
    for (var i = 0; i < st.daily.length; i++) {
      final v = st.daily[i];
      if (v <= 0) continue;
      if (busiest == null || v > busiest.amount) busiest = (day: i + 1, amount: v);
      if (cheapest == null || v < cheapest.amount) cheapest = (day: i + 1, amount: v);
    }
    // Stores by money spent, grouped by their display name.
    final byStore = <String, ({double amount, int visits})>{};
    for (final t in st.txns) {
      final k = storeLabel(t.store);
      final e = byStore[k];
      byStore[k] = (amount: (e?.amount ?? 0) + t.amount, visits: (e?.visits ?? 0) + 1);
    }
    final stores = byStore.entries.toList()
      ..sort((a, b) => b.value.amount != a.value.amount ? b.value.amount.compareTo(a.value.amount) : a.key.compareTo(b.key));
    final relief = [for (final t in st.txns) ...t.items.where((i) => i.relief.isNotEmpty)];
    return RecapData(
      month: month,
      count: st.count,
      total: st.total,
      budget: budget,
      trend: MonthTrend.of(all, month, now),
      topCategory: top == null || st.total <= 0
          ? null
          : (category: top.category, amount: top.amount, percent: (top.amount / st.total * 100).round()),
      busiestDay: busiest,
      cheapestDay: busiest != null && cheapest != null && cheapest.day != busiest.day ? cheapest : null,
      topStore: stores.isEmpty ? null : (store: stores.first.key, amount: stores.first.value.amount, visits: stores.first.value.visits),
      reliefItems: relief.length,
      reliefTotal: st.relief,
    );
  }

  bool get hasBudget => budget > 0;
  bool get underBudget => !hasBudget || total <= budget;
  BudgetStatus get budgetStatus => BudgetStatus.of(total, budget);

  /// "RM 120.00 under your RM 500.00 budget" / "RM 40.00 over..." / '' without a budget.
  String get budgetLine => !hasBudget
      ? ''
      : underBudget
          ? '${formatMoney(budget - total)} under your ${formatMoney(budget)} budget'
          : '${formatMoney(total - budget)} over your ${formatMoney(budget)} budget';
}

/// The month the home card offers a recap for at [now]: this month in its last 3 days, last month in the first 7
/// days of a month; null otherwise.
DateTime? recapWindowMonth(DateTime now) {
  final days = DateTime(now.year, now.month + 1, 0).day;
  if (now.day > days - 3) return DateTime(now.year, now.month);
  if (now.day <= 7) return DateTime(now.year, now.month - 1);
  return null;
}

/// The home card's recap month, if it is in the window and has enough receipts.
DateTime? homeRecapMonth(List<Txn> all, DateTime now) {
  final m = recapWindowMonth(now);
  if (m == null) return null;
  return MonthStats(all, m, now).count >= kRecapMinReceipts ? m : null;
}

/// Past months (before this one) with at least [kRecapMinReceipts] receipts, newest first.
List<DateTime> recapMonths(List<Txn> all, DateTime now) {
  final counts = <DateTime, int>{};
  final current = DateTime(now.year, now.month);
  for (final t in all) {
    final m = DateTime(t.date.year, t.date.month);
    if (!m.isBefore(current)) continue;
    counts[m] = (counts[m] ?? 0) + 1;
  }
  return [for (final e in counts.entries) if (e.value >= kRecapMinReceipts) e.key]..sort((a, b) => b.compareTo(a));
}
