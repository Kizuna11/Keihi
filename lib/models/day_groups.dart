// Groups transactions under day headers ("Today", "Yesterday", then a date) with each day's total, for the Transactions list.
import '../utils/format.dart';
import 'txn.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// One day of a list: its header label, its total and its transactions (in the list's order).
class DayGroup {
  final DateTime day;
  final String label;
  final List<Txn> txns;
  const DayGroup(this.day, this.label, this.txns);

  double get total => txns.fold(0, (a, t) => a + t.amount);
}

/// "Today", "Yesterday", or "Mon, 8 Dec 2026", from [now].
String dayLabel(DateTime day, DateTime now) {
  final d = DateTime(day.year, day.month, day.day);
  final today = DateTime(now.year, now.month, now.day);
  if (d == today) return 'Today';
  if (d == DateTime(today.year, today.month, today.day - 1)) return 'Yesterday';
  return '${_weekdays[d.weekday - 1]}, ${formatDay(d)}';
}

/// [txns] grouped by calendar day, newest day first; inside a day the list's own order is kept. Every transaction
/// is in exactly one group, so the day totals add up to the list total.
List<DayGroup> groupByDay(List<Txn> txns, DateTime now) {
  final byDay = <DateTime, List<Txn>>{};
  for (final t in txns) {
    (byDay[DateTime(t.date.year, t.date.month, t.date.day)] ??= []).add(t);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final d in days) DayGroup(d, dayLabel(d, now), byDay[d]!)];
}
