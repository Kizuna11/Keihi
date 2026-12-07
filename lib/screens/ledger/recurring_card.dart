// The Ledger's monthly bill card: "Looks like a monthly bill: <store>, about RM x", with Add for this month, Remind me monthly and Not recurring.
import 'package:flutter/material.dart';
import '../../services/recurring.dart';
import '../../utils/format.dart';
import '../../widgets/mascot.dart';
import '../../widgets/smart_card.dart';

class RecurringCard extends StatelessWidget {
  final RecurringBill bill;
  final bool reminderOn; // "Remind me monthly" was already chosen on this phone
  final VoidCallback onAdd, onRemind, onNotRecurring, onClose;
  const RecurringCard(
      {super.key,
      required this.bill,
      required this.reminderOn,
      required this.onAdd,
      required this.onRemind,
      required this.onNotRecurring,
      required this.onClose});

  @override
  Widget build(BuildContext context) => SmartCard(
        mood: MascotExpression.happy,
        title: 'Looks like a monthly bill: ${bill.store}, about ${formatMoney(bill.amount)}',
        body: 'Around the ${ordinal(bill.day)} of each month for the last ${bill.months} months. '
            'Not added this month yet.',
        onClose: onClose,
        actions: [
          TextButton(onPressed: onNotRecurring, child: const Text('Not recurring')),
          reminderOn
              ? TextButton.icon(
                  onPressed: null, icon: const Icon(Icons.notifications_active_outlined), label: const Text('Reminder on'))
              : TextButton(onPressed: onRemind, child: const Text('Remind me monthly')),
          FilledButton.tonal(onPressed: onAdd, child: const Text('Add for this month')),
        ],
      );
}
