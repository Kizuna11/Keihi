// Budgets (Settings > Budget and currency): the overall monthly budget and an optional budget per category, each with this month's progress.
import 'package:flutter/material.dart';
import '../../models/budgets.dart';
import '../../models/month_stats.dart';
import '../../models/txn.dart';
import '../../services/reminders.dart';
import '../../services/repo.dart';
import '../../models/budget_status.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/large_title.dart';
import '../../widgets/settings_group.dart';
import '../../widgets/soft_field.dart';
import '../../widgets/skeleton.dart';

/// Reads the signed-in user's profile and transactions once each, and shows [BudgetsView].
class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key});

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  final _profile = Repo.profile();
  final _txns = Repo.txns();

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>>(
        stream: _profile,
        builder: (c, p) => StreamBuilder<List<Txn>>(
          stream: _txns,
          builder: (c, t) => !p.hasData
              ? Scaffold(appBar: AppBar(), body: const ListSkeleton(rows: 5))
              : BudgetsView(
                  profile: p.data!,
                  txns: t.data ?? const [],
                  save: (monthly, byCategory) {
                    // Alerts can come as notifications: Android 13+ asks once.
                    if (byCategory.isNotEmpty) Reminders.instance.askPermission();
                    return Repo.saveBudgets(monthly, byCategory);
                  }),
        ),
      );
}

/// The form. Empty or 0 means no budget. Save writes `monthlyBudget` exactly as Edit details does, and the
/// optional `categoryBudgets` map.
class BudgetsView extends StatefulWidget {
  final Map<String, dynamic> profile;
  final List<Txn> txns;
  final Future<void> Function(double monthly, Map<String, double> byCategory) save;
  final DateTime? now; // tests
  const BudgetsView({super.key, required this.profile, required this.txns, required this.save, this.now});

  /// What Save writes for these field texts: only positive numbers count.
  static ({double monthly, Map<String, double> byCategory}) valuesOf(String monthly, Map<String, String> byCategory) => (
        monthly: double.tryParse(monthly.trim()) ?? 0,
        byCategory: {
          for (final e in byCategory.entries)
            if ((double.tryParse(e.value.trim()) ?? 0) > 0) e.key: double.parse(e.value.trim()),
        },
      );

  @override
  State<BudgetsView> createState() => _BudgetsViewState();
}

class _BudgetsViewState extends State<BudgetsView> {
  static String _text(double v) => v > 0 ? v.toStringAsFixed(2) : '';

  late final _overall = TextEditingController(text: _text(((widget.profile['monthlyBudget'] as num?) ?? 0).toDouble()));
  late final _categories = Repo.categoriesOf(widget.profile);
  late final _byCategory = {
    for (final c in _categories) c: TextEditingController(text: _text(categoryBudgetsOf(widget.profile)[c] ?? 0)),
  };

  @override
  void dispose() {
    _overall.dispose();
    for (final c in _byCategory.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final v = BudgetsView.valuesOf(_overall.text, {for (final e in _byCategory.entries) e.key: e.value.text});
    showSnack(context, 'Budgets saved');
    Navigator.of(context).maybePop();
    await widget.save(v.monthly, v.byCategory);
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    final st = MonthStats(widget.txns, monthOf(now), now);
    return LargeTitlePage(
      title: 'Budgets',
      subtitle: 'A monthly limit overall and per category. Leave a field empty for no limit.',
      bottomBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
          child: FilledButton(onPressed: _save, child: const Text('Save budgets')),
        ),
      ),
      children: [
        SettingsGroup(label: 'Overall', padding: const EdgeInsets.all(Space.m), children: [
          _BudgetField(
            label: 'Monthly budget',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            controller: _overall,
            spent: st.total,
          ),
        ]),
        SettingsGroup(label: 'By category', padding: const EdgeInsets.all(Space.m), children: [
          for (final c in _categories)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: _BudgetField(label: c, icon: CategoryIcon(c), controller: _byCategory[c]!, spent: st.byCat[c] ?? 0),
            ),
        ]),
        const SettingsGroup(label: 'Currency', children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.payments_outlined),
            title: Text('Ringgit Malaysia (RM)'),
            subtitle: Text('Budgets and totals are in RM. A receipt in another currency counts at the rate you saved it with.'),
          ),
        ]),
      ],
    );
  }
}

/// A soft RM field with a progress bar for this month under it.
class _BudgetField extends StatelessWidget {
  final String label;
  final Widget icon;
  final TextEditingController controller;
  final double spent;
  const _BudgetField({required this.label, required this.icon, required this.controller, required this.spent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        icon,
        const SizedBox(width: Space.s),
        Expanded(child: Text(label, style: tt.titleSmall)),
      ]),
      const SizedBox(height: Space.s),
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: money(tt.bodyLarge),
        decoration: softFieldDecoration(context,
            label: 'Budget for $label', prefixIcon: const RmPrefix(), prefixIconConstraints: RmPrefix.constraints),
      ),
      const SizedBox(height: Space.s),
      // Follows the field as it is typed.
      ListenableBuilder(
        listenable: controller,
        builder: (c, _) {
          final limit = double.tryParse(controller.text.trim()) ?? 0;
          final over = limit > 0 && spent > limit;
          final text = limit > 0
              ? '${formatMoney(spent)} of ${formatMoney(limit)} this month'
              : '${formatMoney(spent)} this month · no limit';
          return Semantics(
            label: limit > 0 ? '$label: ${(spent / limit * 100).round()}% of the budget used this month' : text,
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (limit > 0)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (spent / limit).clamp(0, 1).toDouble(),
                    minHeight: 8,
                    color: BudgetStatus.of(spent, limit).color(context, normal: cs.primary),
                  ),
                ),
              const SizedBox(height: Space.xs),
              Text(text, style: money(tt.bodySmall)?.copyWith(color: over ? cs.error : cs.onSurfaceVariant)),
            ]),
          );
        },
      ),
    ]);
  }
}
