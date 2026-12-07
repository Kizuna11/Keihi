// Picks the Ledger's one smart card (budget alert, then the monthly recap, then a monthly bill, then the monthly insight) and shows it; nothing when there is none.
import 'package:flutter/material.dart';
import '../../models/budget_status.dart';
import '../../models/budgets.dart';
import '../../models/month_stats.dart';
import '../../models/recap.dart';
import '../../models/txn.dart';
import '../../services/device_store.dart';
import '../../services/recurring.dart';
import '../../services/reminders.dart';
import '../../services/repo.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mascot.dart';
import '../../widgets/motion.dart';
import '../../widgets/sheet.dart';
import '../../widgets/smart_card.dart';
import '../profile/budgets_page.dart';
import '../recap/recap_page.dart';
import '../scan/review_page.dart';
import 'insight_card.dart';
import 'recurring_card.dart';
import 'transactions_page.dart';

/// The card to show, if any: the fullest category budget alert of the current month.
BudgetAlert? topBudgetAlert(Map<String, dynamic>? profile, List<Txn> all, DateTime now) {
  final st = MonthStats(all, monthOf(now), now);
  final alerts = budgetAlerts(
      budgets: categoryBudgetsOf(profile), spent: st.byCat, dismissed: dismissedAlerts(profile, monthOf(now)));
  return alerts.isEmpty ? null : alerts.first;
}

/// The monthly insight card shows from this many receipts in the month, unless closed for the month (optional
/// profile field `insightDismissed`, the month key).
const kInsightMinReceipts = 3;

bool showInsightCard(Map<String, dynamic>? profile, List<Txn> all, DateTime now) =>
    MonthStats(all, monthOf(now), now).count >= kInsightMinReceipts &&
    profile?['insightDismissed'] != monthKey(monthOf(now));

class SmartCardSlot extends StatefulWidget {
  final Map<String, dynamic>? profile;
  final List<Txn> all;
  const SmartCardSlot({super.key, required this.profile, required this.all});

  @override
  State<SmartCardSlot> createState() => _SmartCardSlotState();
}

class _SmartCardSlotState extends State<SmartCardSlot> {
  // Monthly bills closed for a month or marked "Not recurring" (users/{uid}/recurringDismissed).
  final _dismissed = Repo.recurringDismissed();
  String? _reminderKey;
  Future<bool>? _reminderOn;

  // Recap cards closed with "Later", per account and month: kept on this phone only (not in Firestore).
  Set<String> _recapClosed = const {};
  static String _recapKey(String month) => 'recapClosed:${Repo.uid}:$month';

  @override
  void initState() {
    super.initState();
    final m = recapWindowMonth(DateTime.now());
    if (m != null) {
      DeviceStore.instance.get<bool>(_recapKey(monthKey(m))).then((closed) {
        if (mounted && closed == true) setState(() => _recapClosed = {monthKey(m)});
      });
    }
  }

  void _closeRecap(DateTime m) {
    setState(() => _recapClosed = {..._recapClosed, monthKey(m)});
    DeviceStore.instance.set(_recapKey(monthKey(m)), true);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, Map<String, dynamic>>>(
        stream: _dismissed,
        builder: (c, d) => _card(context, d.data ?? const {}),
      );

  Widget _card(BuildContext context, Map<String, Map<String, dynamic>> dismissed) {
    final profile = widget.profile, all = widget.all;
    final now = DateTime.now();
    final alert = topBudgetAlert(profile, all, now);
    final month = monthOf(now);
    final recapMonth = alert == null ? homeRecapMonth(all, now) : null;
    final recap = recapMonth != null && !_recapClosed.contains(monthKey(recapMonth)) ? recapMonth : null;
    final bill = alert == null && recap == null ? recurringSuggestion(all, now, dismissed, monthKey(month)) : null;
    // In priority order; only the first that has something shows.
    final Widget card = alert != null
        ? BudgetAlertCard(
            key: ValueKey('budget-${alert.category}-${alert.threshold}'),
            alert: alert,
            onClose: () => Repo.dismissBudgetAlert(monthKey(now), alert.category, alert.threshold),
            onOpen: () => openPage(context, const BudgetsPage()),
          )
        : recap != null
            ? RecapSmartCard(
                key: ValueKey('recap-${monthKey(recap)}'),
                month: recap,
                all: all,
                onOpen: () => openRecap(context, all, recap,
                    budget: ((profile?['monthlyBudget']) as num?)?.toDouble() ?? 0),
                onClose: () => _closeRecap(recap),
              )
        : bill != null
            ? _recurring(context, bill, now)
        : showInsightCard(profile, all, now)
            ? InsightSmartCard(
                key: ValueKey('insight-${monthKey(month)}'),
                all: all,
                month: month,
                onOpen: () => openPage(context, TransactionsPage(month: month)),
                onClose: () => Repo.saveProfile({'insightDismissed': monthKey(month)}),
              )
            : const SizedBox.shrink(key: ValueKey('none'));
    return FadeSwitcher(child: card);
  }

  Widget _recurring(BuildContext context, RecurringBill bill, DateTime now) {
    final uid = Repo.uid;
    if (_reminderKey != bill.key) {
      _reminderKey = bill.key;
      _reminderOn = Reminders.instance.hasMonthly(uid, bill.key);
    }
    return FutureBuilder<bool>(
      key: ValueKey('recurring-${bill.key}'),
      future: _reminderOn,
      builder: (c, r) => RecurringCard(
        bill: bill,
        reminderOn: r.data ?? false,
        // A filled-in Add expense; nothing is saved until the user saves it.
        onAdd: () => showKeihiSheet<void>(context,
            tall: true, builder: (_) => ReviewPage.manual(prefill: bill.draftFor(now), source: 'recurring')),
        onRemind: () async {
          await Reminders.instance.askPermission();
          await Reminders.instance.remindMonthly(uid, bill);
          if (!mounted) return;
          setState(() => _reminderOn = Future.value(true));
          showSnack(this.context,
              'Keihi will remind you on the ${ordinal(monthlyReminderDay(bill.day))} of each month.');
        },
        onNotRecurring: () async {
          final hadReminder = r.data ?? false;
          Repo.dismissRecurring(bill.key);
          Reminders.instance.stopMonthly(uid, bill.key);
          showSnack(context, "${bill.store} won't be suggested again", actionLabel: 'Undo', onAction: () {
            Repo.undoDismissRecurring(bill.key);
            if (hadReminder) Reminders.instance.remindMonthly(uid, bill);
          });
        },
        onClose: () => Repo.dismissRecurring(bill.key, month: monthKey(monthOf(now))),
      ),
    );
  }
}

/// "Food budget: 85% used" with this month's numbers and a bar.
class BudgetAlertCard extends StatelessWidget {
  final BudgetAlert alert;
  final VoidCallback onClose, onOpen;
  const BudgetAlertCard({super.key, required this.alert, required this.onClose, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final over = alert.threshold >= 100;
    return SmartCard(
      mood: over ? MascotExpression.worried : MascotExpression.idle,
      title: over ? '${alert.category} budget used up' : '${alert.category} budget: ${alert.percent}% used',
      body: '${formatMoney(alert.spent)} of ${formatMoney(alert.limit)} this month'
          '${over ? ', ${formatMoney(alert.spent - alert.limit)} over' : ''}.',
      extra: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: (alert.spent / alert.limit).clamp(0, 1).toDouble(),
          minHeight: 6,
          color: BudgetStatus.of(alert.spent, alert.limit).color(context, normal: cs.primary),
          backgroundColor: cs.surface.withValues(alpha: 0.6),
        ),
      ),
      onClose: onClose,
      actions: [
        TextButton(onPressed: onClose, child: const Text('Got it')),
        FilledButton.tonal(onPressed: onOpen, child: const Text('Budgets')),
      ],
    );
  }
}

/// "Your November recap is ready": in the last 3 days of a month and the first 7 days of the next.
class RecapSmartCard extends StatelessWidget {
  final DateTime month;
  final List<Txn> all;
  final VoidCallback onOpen, onClose;
  const RecapSmartCard({super.key, required this.month, required this.all, required this.onOpen, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final st = MonthStats(all, month, DateTime.now());
    return SmartCard(
      mood: MascotExpression.happy,
      title: 'Your ${monthNames[month.month - 1]} recap is ready',
      body: '${plural(st.count, 'receipt')}, ${formatMoney(st.total)}. A quick look back in a few taps.',
      onClose: onClose,
      actions: [
        TextButton(onPressed: onClose, child: const Text('Later')),
        FilledButton.tonal(onPressed: onOpen, child: const Text('Open recap')),
      ],
    );
  }
}
