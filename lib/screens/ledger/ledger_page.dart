// UC02: Financial ledger dashboard: month total, budget, stats, categories, tax relief and recent transactions.
import 'package:flutter/material.dart';
import '../../models/month_stats.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../utils/format.dart';
import '../../widgets/budget_card.dart';
import '../../widgets/category_card.dart';
import '../../widgets/daily_chart.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/month_bar.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/relief_card.dart';
import '../../widgets/section_card.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/transaction_tile.dart';
import '../scan/review_page.dart';
import 'transactions_page.dart';

class LedgerPage extends StatefulWidget {
  final VoidCallback onScan, onProfile;
  const LedgerPage({super.key, required this.onScan, required this.onProfile});

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  DateTime _month = monthOf(DateTime.now());

  @override
  Widget build(BuildContext context) => Scaffold(
        // UC07 (manual entry): add an expense without a receipt.
        floatingActionButton: FloatingActionButton.extended(
            heroTag: 'addExpense',
            onPressed: () => openPage(context, const ReviewPage.manual()),
            icon: const Icon(Icons.add),
            label: const Text('Add expense')),
        body: SafeArea(
          child: StreamBuilder<Map<String, dynamic>>(
            stream: Repo.profile(),
            builder: (c, p) => StreamBuilder<List<Txn>>(
              stream: Repo.txns(),
              builder: (c, s) {
                if (s.hasError) return Center(child: Text('Failed to load: ${s.error}'));
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                final all = s.data!;
                final st = MonthStats(all, _month, DateTime.now());
                final budget = ((p.data?['monthlyBudget']) as num?)?.toDouble() ?? 0;
                final name = (p.data?['name'] ?? '') as String;
                void seeAll() =>
                    openPage(context, TransactionsPage(month: _month));
                return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                  ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    leading: GestureDetector(onTap: widget.onProfile, child: ProfileAvatar(p.data, radius: 22)),
                    title: Text(name.isEmpty ? 'Hi there' : 'Hi, $name',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  MonthBar(month: _month, onChanged: (m) => setState(() => _month = m!)),
                  BudgetCard(st: st, budget: budget, onSetBudget: widget.onProfile, onTap: seeAll),
                  StatGrid(st),
                  if (st.total > 0) CategoryCard(st),
                  ReliefCard(all: all, year: _month.year),
                  SectionCard(
                    title: st.isCurrent ? 'Recent transactions' : 'Transactions in ${monthNames[_month.month - 1]}',
                    trailing: st.count > 0 ? TextButton(onPressed: seeAll, child: const Text('See all')) : null,
                    child: all.isEmpty
                        ? _EmptyTxns(onScan: widget.onScan)
                        : st.txns.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text('No transactions in ${monthLabel(_month)}.',
                                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
                            : Column(children: [for (final t in st.txns.take(5)) TransactionTile(t)]),
                  ),
                  if (st.total > 0) DailyChart(st),
                ]);
              },
            ),
          ),
        ),
      );
}

class _EmptyTxns extends StatelessWidget {
  final VoidCallback onScan;
  const _EmptyTxns({required this.onScan});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Column(children: [
            Icon(Icons.receipt_long_outlined, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 8),
            const Text('No transactions yet'),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
                onPressed: onScan, icon: const Icon(Icons.document_scanner), label: const Text('Scan a receipt')),
          ]),
        ),
      );
}
