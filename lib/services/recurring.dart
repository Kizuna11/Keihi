// Recurring bill suggestions: the same store, a similar amount (within 10%) on a similar day (within 5 days) for 3 or more months in a row. Pure Dart; nothing is ever saved automatically.
import '../models/txn.dart';
import 'repo.dart';

const kRecurringMinMonths = 3;
const kRecurringAmountTolerance = 0.10;
const kRecurringDayTolerance = 5;

/// A bill that looks monthly, as seen in the receipts up to last month.
class RecurringBill {
  final String key; // Repo.storeKey of the store
  final String store, category, payment;
  final double amount; // the average of the months in a row
  final int day; // the usual day of the month
  final int months; // how many months in a row, ending last month
  const RecurringBill(
      {required this.key,
      required this.store,
      required this.category,
      required this.payment,
      required this.amount,
      required this.day,
      required this.months});

  /// The day of [now]'s month for this bill (the 31st is the 30th in a 30-day month), not after today.
  DateTime dateIn(DateTime now) {
    final last = DateTime(now.year, now.month + 1, 0).day;
    final d = DateTime(now.year, now.month, day > last ? last : day);
    return d.isAfter(now) ? DateTime(now.year, now.month, now.day) : d;
  }

  /// The receipt that "Add for this month" starts from (the user checks it and saves it).
  Txn draftFor(DateTime now) => Txn(
      store: store,
      amount: double.parse(amount.toStringAsFixed(2)),
      date: dateIn(now),
      category: category,
      payment: payment,
      source: 'recurring');
}

int _monthIndex(DateTime d) => d.year * 12 + d.month - 1;

bool _similarAmount(double a, double ref) => (a - ref).abs() <= ref.abs() * kRecurringAmountTolerance;

/// Every store that looks like a monthly bill not yet added this month, soonest day first.
/// The run of months must end last month; this month only counts to say it is already added.
List<RecurringBill> recurringBills(Iterable<Txn> all, DateTime now) {
  final groups = <String, List<Txn>>{};
  for (final t in all) {
    final k = Repo.storeKey(t.store);
    if (k.isEmpty || t.amount <= 0) continue;
    (groups[k] ??= []).add(t);
  }
  final thisMonth = _monthIndex(now);
  final found = <RecurringBill>[];
  for (final MapEntry(key: key, value: txns) in groups.entries) {
    final byMonth = <int, List<Txn>>{};
    for (final t in txns) {
      (byMonth[_monthIndex(t.date)] ??= []).add(t);
    }
    RecurringBill? best;
    // Each receipt of last month can start a run.
    for (final anchor in byMonth[thisMonth - 1] ?? const <Txn>[]) {
      final run = [anchor];
      for (var m = thisMonth - 2; byMonth[m] != null; m--) {
        final match = byMonth[m]!
            .where((t) =>
                _similarAmount(t.amount, anchor.amount) && (t.date.day - anchor.date.day).abs() <= kRecurringDayTolerance)
            .firstOrNull;
        if (match == null) break;
        run.add(match);
      }
      if (run.length < kRecurringMinMonths || (best != null && best.months >= run.length)) continue;
      best = RecurringBill(
        key: key,
        store: anchor.store,
        category: anchor.category,
        payment: anchor.payment,
        amount: run.fold(0.0, (a, t) => a + t.amount) / run.length,
        day: (run.fold(0, (a, t) => a + t.date.day) / run.length).round(),
        months: run.length,
      );
    }
    if (best == null) continue;
    // Already added this month: nothing to suggest.
    final added = (byMonth[thisMonth] ?? const <Txn>[]).any((t) => _similarAmount(t.amount, best!.amount));
    if (!added) found.add(best);
  }
  return found..sort((a, b) => a.day.compareTo(b.day));
}

/// The bill for the Ledger card: not closed or marked "Not recurring" ([dismissed]: store key -> its
/// users/{uid}/recurringDismissed document), and due within [kRecurringDayTolerance] days or already past due.
RecurringBill? recurringSuggestion(
    Iterable<Txn> all, DateTime now, Map<String, Map<String, dynamic>> dismissed, String month) {
  for (final b in recurringBills(all, now)) {
    final d = dismissed[b.key];
    if (d != null && (d['notRecurring'] == true || d['snoozedMonth'] == month)) continue;
    if (now.day >= b.day - kRecurringDayTolerance) return b;
  }
  return null;
}

/// "1st", "2nd", "23rd".
String ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return switch (n % 10) { 1 => '${n}st', 2 => '${n}nd', 3 => '${n}rd', _ => '${n}th' };
}
