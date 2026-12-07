// Category budgets: the optional profile map categoryBudgets (category -> RM a month), and the 80% / 100% alerts.

/// Reads the optional `categoryBudgets` profile field. Missing, malformed or non-positive values are ignored, so an
/// older profile has no category budgets.
Map<String, double> categoryBudgetsOf(Map<String, dynamic>? profile) {
  final raw = profile?['categoryBudgets'];
  if (raw is! Map) return const {};
  return {
    for (final e in raw.entries)
      if (e.value is num && (e.value as num) > 0) e.key.toString(): (e.value as num).toDouble(),
  };
}

/// "2026-12": the key of a month in `budgetAlertsDismissed` and in users/{uid}/insights.
String monthKey(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';

/// The thresholds a category alert can reach, in percent of its budget.
const kBudgetThresholds = [80, 100];

/// One category at or over 80% of its budget this month.
class BudgetAlert {
  final String category;
  final double spent, limit;
  final int threshold; // 80 or 100: the highest one reached
  const BudgetAlert({required this.category, required this.spent, required this.limit, required this.threshold});

  int get percent => (spent / limit * 100).round();

  @override
  String toString() => 'BudgetAlert($category $threshold%: $spent / $limit)';
}

/// The highest threshold each category reached and the user already closed this month, from the optional profile
/// field `budgetAlertsDismissed` ({"2026-12": {"Food": 80}}).
Map<String, int> dismissedAlerts(Map<String, dynamic>? profile, DateTime month) {
  final all = profile?['budgetAlertsDismissed'];
  final m = all is Map ? all[monthKey(month)] : null;
  if (m is! Map) return const {};
  return {for (final e in m.entries) if (e.value is num) e.key.toString(): (e.value as num).toInt()};
}

/// Categories that reached a threshold this month that the user has not closed yet, the fullest first. Each
/// category alerts once at 80% and once more at 100% per month.
List<BudgetAlert> budgetAlerts(
    {required Map<String, double> budgets, required Map<String, double> spent, Map<String, int> dismissed = const {}}) {
  final out = <BudgetAlert>[];
  for (final e in budgets.entries) {
    final s = spent[e.key] ?? 0;
    final reached = kBudgetThresholds.lastWhere((t) => s >= e.value * t / 100, orElse: () => 0);
    if (reached == 0 || reached <= (dismissed[e.key] ?? 0)) continue;
    out.add(BudgetAlert(category: e.key, spent: s, limit: e.value, threshold: reached));
  }
  out.sort((a, b) => (b.spent / b.limit).compareTo(a.spent / a.limit));
  return out;
}
