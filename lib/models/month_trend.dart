// The month total compared with the same number of days of the previous month, and daily totals for the sparkline.
import 'month_stats.dart';
import 'txn.dart';

/// This month's spending against the first [days] days of the previous month ([days] = days so far in the current
/// month, the whole month for a past one). Display only.
class MonthTrend {
  final double current, previous;
  final int days;
  const MonthTrend({required this.current, required this.previous, required this.days});

  /// null when the previous month has no receipts (or nothing in its first [days] days): there is nothing to compare.
  static MonthTrend? of(List<Txn> all, DateTime month, DateTime now) {
    final st = MonthStats(all, month, now);
    final prev = MonthStats(all, DateTime(month.year, month.month - 1), now);
    if (prev.count == 0) return null;
    final days = st.isCurrent ? now.day : st.daily.length;
    double sum(List<double> d, int n) => d.take(n).fold(0, (a, v) => a + v);
    final previous = sum(prev.daily, days); // take() stops at the end of a shorter month
    if (previous <= 0) return null;
    return MonthTrend(current: sum(st.daily, days), previous: previous, days: days);
  }

  /// Rounded change in percent: negative when spending went down.
  int get percent => ((current - previous) / previous * 100).round();

  bool get down => percent < 0;
  bool get same => percent == 0;

  /// "down 12% vs last month", "up 8% vs last month", "same as last month".
  String get label => same ? 'same as last month' : '${down ? 'down' : 'up'} ${percent.abs()}% vs last month';

  /// The same in a full sentence for screen readers.
  String get semantics => same
      ? 'About the same as the same days last month'
      : 'Spending ${down ? 'down' : 'up'} ${percent.abs()}% compared with the first $days days of last month';
}

/// Spending per day for the [days] days ending on [end] (oldest first), across month boundaries.
List<double> dailyTotals(List<Txn> all, DateTime end, {int days = 14}) {
  final last = DateTime(end.year, end.month, end.day);
  final first = DateTime(last.year, last.month, last.day - (days - 1));
  final out = List<double>.filled(days, 0);
  for (final t in all) {
    final d = DateTime(t.date.year, t.date.month, t.date.day);
    if (d.isBefore(first) || d.isAfter(last)) continue;
    // Calendar days, not 24 h steps, so daylight saving can't shift a receipt into the wrong slot.
    final i = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    out[i] += t.amount;
  }
  return out;
}
