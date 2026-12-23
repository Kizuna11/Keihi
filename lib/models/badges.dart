// Streaks and badges, calculated from the user's receipts and learned stores every time (nothing is stored in Firestore).
import 'package:flutter/material.dart' show IconData, Icons;
import '../memory/store_groups.dart';
import '../memory/store_memory.dart';
import 'month_stats.dart';
import 'txn.dart';

export 'greetings.dart' show receiptStreak;

/// The longest run of consecutive days with at least one receipt, ever.
int longestStreak(List<Txn> all) {
  final days = {for (final t in all) DateTime.utc(t.date.year, t.date.month, t.date.day)}.toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in days) {
    run = prev != null && d.difference(prev).inDays == 1 ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

enum BadgeId { firstScan, streak7, receipts30, reliefFinder, underBudget, storeTeacher }

/// A badge: what it is, how to get it, and whether it is unlocked.
class KeihiBadge {
  final BadgeId id;
  final String title, hint;
  final IconData icon;
  final bool unlocked;
  const KeihiBadge(this.id, this.title, this.hint, this.icon, this.unlocked);
}

/// Every badge, in order, for these receipts, learned stores and monthly budget.
///
/// Under budget: a finished month (before this one) with spending that stayed within [monthlyBudget]. Keihi
/// keeps only the current budget, so past months are checked against it.
List<KeihiBadge> badgesFor({required List<Txn> all, required List<StoreMemory> stores, required double monthlyBudget, required DateTime now}) {
  final scanned = all.any((t) => !t.isManual);
  final relief = all.any((t) => t.items.any((i) => i.relief.isNotEmpty));
  final current = monthOf(now);
  final months = {for (final t in all) monthOf(t.date)}.where((m) => m.isBefore(current));
  final under = monthlyBudget > 0 &&
      months.any((m) {
        final total = MonthStats(all, m, now).total;
        return total > 0 && total <= monthlyBudget;
      });
  final learned = groupStores(stores).length;
  return [
    KeihiBadge(BadgeId.firstScan, 'First scan', 'Scan your first receipt', Icons.document_scanner_outlined, scanned),
    KeihiBadge(BadgeId.streak7, '7-day streak', 'Save a receipt 7 days in a row', Icons.local_fire_department_outlined,
        longestStreak(all) >= 7),
    KeihiBadge(BadgeId.receipts30, '30 receipts', 'Save 30 receipts (${all.length.clamp(0, 30)} so far)',
        Icons.receipt_long_outlined, all.length >= 30),
    KeihiBadge(BadgeId.reliefFinder, 'Tax relief finder', 'Save a receipt with a tax relief item', Icons.account_balance_rounded,
        relief),
    KeihiBadge(BadgeId.underBudget, 'Under budget', 'Finish a month within your monthly budget', Icons.verified_outlined,
        under),
    KeihiBadge(BadgeId.storeTeacher, 'Store teacher', 'Teach Keihi 5 stores ($learned so far)', Icons.school_outlined,
        learned >= 5),
  ];
}

/// The unlocked badges not celebrated yet on this phone, given the ids already [shown].
List<KeihiBadge> newlyUnlocked(List<KeihiBadge> badges, Set<String> shown) =>
    [for (final b in badges) if (b.unlocked && !shown.contains(b.id.name)) b];
