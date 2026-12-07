// After a receipt is saved: notifies category budget alerts (80% / 100%) once each per month. Never blocks or fails the save.
import 'dart:async';
import '../models/budgets.dart';
import '../models/month_stats.dart';
import 'reminders.dart';
import 'repo.dart';

/// Not awaited by the caller. Reads the profile and transactions from Firestore's local cache (the save is
/// already in it) and notifies new alerts the user hasn't closed.
void checkBudgetAlertsAfterSave() {
  unawaited(() async {
    try {
      final uid = Repo.uid;
      final profile = await Repo.profile().first.timeout(const Duration(seconds: 10));
      final budgets = categoryBudgetsOf(profile);
      if (budgets.isEmpty) return;
      final all = await Repo.txns().first.timeout(const Duration(seconds: 10));
      final now = DateTime.now();
      final month = monthOf(now);
      final alerts = budgetAlerts(
          budgets: budgets, spent: MonthStats(all, month, now).byCat, dismissed: dismissedAlerts(profile, month));
      for (final a in alerts) {
        await Reminders.instance.budgetAlert(uid, month, a);
      }
    } catch (_) {}
  }());
}
