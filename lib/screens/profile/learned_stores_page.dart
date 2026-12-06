// Learned stores screen: lists what Keihi remembers per store, with a way to forget it.
import 'package:flutter/material.dart';
import '../../memory/store_memory.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/motion.dart';

/// Everything the app remembers per store, with a way to forget a store or everything.
class LearnedStoresPage extends StatelessWidget {
  const LearnedStoresPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<List<StoreMemory>>(
      stream: Repo.storeMemoriesStream(),
      builder: (c, s) {
        final list = s.data ?? const <StoreMemory>[];
        return Scaffold(
          appBar: AppBar(title: const Text('Learned stores'), actions: [
            if (list.isNotEmpty)
              TextButton(
                onPressed: () async {
                  if (await confirmDialog(context,
                      title: 'Forget everything?',
                      body: 'Keihi will stop filling in details from your past receipts. '
                          'Saved transactions are not deleted.',
                      confirmLabel: 'Forget',
                      destructive: true)) {
                    await Repo.forgetAllStores();
                  }
                },
                child: const Text('Forget all'),
              ),
          ]),
          body: FadeSwitcher(
            child: !s.hasData
                ? const Center(key: ValueKey('loading'), child: CircularProgressIndicator())
                : StaggerScope(
                    key: const ValueKey('content'),
                    child: ListView(padding: const EdgeInsets.all(Space.m), children: [
                      Text(
                        'When you save a receipt, Keihi remembers your choices for that store and fills them in next time. '
                        'This stays in your account and is not used to train the AI.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: Space.m),
                      if (list.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(Space.l),
                          child: Text('Nothing learned yet. Scan and save a receipt to start.',
                              textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                        ),
                      for (final (i, m) in list.indexed) Stagger(index: i, child: _StoreCard(m)),
                    ]),
                  ),
          ),
        );
      },
    );
  }
}

/// One learned store: what was remembered, and a button to forget it.
class _StoreCard extends StatelessWidget {
  final StoreMemory memory;
  const _StoreCard(this.memory);

  @override
  Widget build(BuildContext context) {
    final m = memory;
    final reliefItems = m.items.values.where((i) => i.relief.isNotEmpty).length;
    return Card(
      margin: const EdgeInsets.only(bottom: Space.s),
      child: ListTile(
        leading: CategoryAvatar(m.category),
        title: Text(storeLabel(m.name)),
        subtitle: Text(
          [
            if (m.to.isNotEmpty && m.from.isNotEmpty) 'Printed as "${m.from}"',
            if (m.category.isNotEmpty) m.category,
            if (m.payment.isNotEmpty) m.payment,
            if (m.totalLabel.isNotEmpty) 'Total row "${m.totalLabel}"',
            if (reliefItems > 0) '$reliefItems tax relief items',
            if (m.scans > 0) plural(m.scans, 'scan'),
          ].join(' • '),
        ),
        trailing: IconButton(
          tooltip: 'Forget this store',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            if (await confirmDialog(context,
                title: 'Forget ${m.name}?',
                body: 'The next receipt from this store will be read without your past choices.',
                confirmLabel: 'Forget',
                destructive: true)) {
              await Repo.forgetStore(m.key);
            }
          },
        ),
      ),
    );
  }
}
