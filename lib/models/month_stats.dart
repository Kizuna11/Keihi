// Totals for one month of transactions, computed for the ledger dashboard (UC02).
import 'package:flutter/material.dart';
import 'txn.dart';

DateTime monthOf(DateTime d) => DateTime(d.year, d.month);
bool isInMonth(Txn t, DateTime m) => t.date.year == m.year && t.date.month == m.month;

/// Numbers shown on the dashboard for the selected [month].
class MonthStats {
  final DateTime month;
  final bool isCurrent;
  final List<Txn> txns; // in the month, newest first
  final double total, today, week, dailyAvg, relief;
  final Map<String, double> byCat;
  final List<double> daily; // index 0 = day 1

  factory MonthStats(List<Txn> all, DateTime month, DateTime now) {
    final isCurrent = month == monthOf(now);
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(const Duration(days: 6));
    final txns = all.where((t) => isInMonth(t, month)).toList();
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final daily = List<double>.filled(days, 0);
    final byCat = <String, double>{};
    for (final t in txns) {
      daily[t.date.day - 1] += t.amount;
      byCat[t.category] = (byCat[t.category] ?? 0) + t.amount;
    }
    final total = txns.fold<double>(0, (a, t) => a + t.amount);
    double sumFrom(DateTime from) => all.where((t) => !t.date.isBefore(from)).fold(0, (a, t) => a + t.amount);
    return MonthStats._(month, isCurrent, txns, total, sumFrom(today), sumFrom(weekStart),
        total / (isCurrent ? now.day : days), txns.fold(0, (a, t) => a + t.reliefTotal), byCat, daily);
  }

  MonthStats._(this.month, this.isCurrent, this.txns, this.total, this.today, this.week, this.dailyAvg, this.relief,
      this.byCat, this.daily);

  int get count => txns.length;

  /// Day of the month with the most spending (1-based), or 0 if nothing was spent.
  int get topDay {
    var best = 0;
    for (var i = 0; i < daily.length; i++) {
      if (daily[i] > 0 && (best == 0 || daily[i] > daily[best - 1])) best = i + 1;
    }
    return best;
  }
}
