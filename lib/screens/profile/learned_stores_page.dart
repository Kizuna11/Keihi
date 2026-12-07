// Teach Keihi, the Manage screen (Profile > What Keihi has learned > Manage, Settings > Learned stores): search, Needs attention, suggested merges, swipe to forget with Undo.
import 'package:flutter/material.dart';
import '../../memory/store_groups.dart';
import '../../memory/store_memory.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mascot.dart';
import '../../widgets/soft_field.dart';
import 'store_sheet.dart';

/// Reads the signed-in user's learned stores, receipts and categories (one subscription each).
class LearnedStoresPage extends StatefulWidget {
  const LearnedStoresPage({super.key});

  @override
  State<LearnedStoresPage> createState() => _LearnedStoresPageState();
}

class _LearnedStoresPageState extends State<LearnedStoresPage> {
  final _stores = Repo.storeMemoriesStream();
  final _txns = Repo.txns();
  final _profile = Repo.profile();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<StoreMemory>>(
        stream: _stores,
        builder: (c, s) => StreamBuilder<List<Txn>>(
          stream: _txns,
          builder: (c, t) => StreamBuilder<Map<String, dynamic>>(
            stream: _profile,
            builder: (c, p) => ManageStoresView(
              stores: s.data,
              txns: t.data ?? const [],
              categories: Repo.categoriesOf(p.data),
              onForgetAll: Repo.forgetAllStores,
            ),
          ),
        ),
      );
}

/// The screen for this data. [stores] is null while loading.
class ManageStoresView extends StatefulWidget {
  final List<StoreMemory>? stores;
  final List<Txn> txns;
  final List<String> categories;
  final Future<void> Function() onForgetAll;
  final StoreActions actions;
  const ManageStoresView(
      {super.key,
      required this.stores,
      required this.txns,
      required this.categories,
      required this.onForgetAll,
      this.actions = StoreActions.repo});

  @override
  State<ManageStoresView> createState() => _ManageStoresViewState();
}

class _ManageStoresViewState extends State<ManageStoresView> {
  final _search = TextEditingController();
  bool _attention = false;
  bool _showDuplicates = false;
  final _hidden = <String>{}; // swiped away; gone from the list at once, back on Undo

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _forgetAll() async {
    if (await confirmDialog(context,
        title: 'Forget everything?',
        body: 'Keihi will stop filling in details from your past receipts. Saved transactions are not deleted.',
        confirmLabel: 'Forget',
        destructive: true)) {
      await widget.onForgetAll();
    }
  }

  void _open(StoreGroup g, List<StoreGroup> all) => showStoreSheet(context,
      group: g, all: all, txns: widget.txns, categories: widget.categories, actions: widget.actions);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final stores = widget.stores;
    final groups =
        stores == null ? const <StoreGroup>[] : groupStores(stores.where((m) => !_hidden.contains(m.key)));
    final suggestions = duplicateSuggestions(groups);
    final q = normStoreKey(_search.text);
    final shown = [
      for (final g in groups)
        if ((q.isEmpty || g.normNames.any((n) => n.contains(q)) || g.category.toLowerCase().contains(q)) &&
            (!_attention || needsAttention(g, suggestions)))
          g
    ];
    final attentionCount = groups.where((g) => needsAttention(g, suggestions)).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Learned stores'), actions: [
        if (groups.isNotEmpty) TextButton(onPressed: _forgetAll, child: const Text('Forget all')),
      ]),
      body: stores == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.l + MediaQuery.paddingOf(context).bottom), children: [
              Text(
                'Teach Keihi how to file each store. When you save a receipt, Keihi remembers your choices for that '
                'store and fills them in next time. This stays in your account and is not used to train the AI.',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: Space.m),
              if (groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Space.l),
                  child: Column(children: [
                    const Mascot(size: 72, expression: MascotExpression.sleepy),
                    const SizedBox(height: Space.m),
                    Text('Nothing learned yet. Scan and save a receipt to start.',
                        textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  ]),
                )
              else ...[
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: softFieldDecoration(context, label: 'Search stores', prefixIcon: const Icon(Icons.search)),
                ),
                const SizedBox(height: Space.s),
                Wrap(spacing: Space.s, children: [
                  FilterChip(
                    label: Text('Needs attention ($attentionCount)'),
                    selected: _attention,
                    onSelected: (v) => setState(() => _attention = v),
                  ),
                ]),
                const SizedBox(height: Space.m),
                if (suggestions.isNotEmpty) _duplicates(context, suggestions, groups),
                for (final g in shown) _row(context, g, groups),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(Space.l),
                    child: Text(_attention ? 'Nothing needs attention.' : 'No store matches "${_search.text}".',
                        textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  ),
              ],
            ]),
    );
  }

  /// "N possible duplicates", with Merge and "Not the same" for each. Nothing is merged without a tap and a confirm.
  Widget _duplicates(BuildContext context, List<DuplicateSuggestion> suggestions, List<StoreGroup> all) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      color: cs.tertiaryContainer,
      margin: const EdgeInsets.only(bottom: Space.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(
          minTileHeight: 56,
          leading: Icon(Icons.merge_type, color: cs.onTertiaryContainer),
          title: Text(plural(suggestions.length, 'possible duplicate'),
              style: tt.titleSmall?.copyWith(color: cs.onTertiaryContainer)),
          subtitle: Text('The same store saved more than once', style: TextStyle(color: cs.onTertiaryContainer)),
          trailing: Icon(_showDuplicates ? Icons.expand_less : Icons.expand_more, color: cs.onTertiaryContainer),
          onTap: () => setState(() => _showDuplicates = !_showDuplicates),
        ),
        if (_showDuplicates)
          for (final s in suggestions)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.s, Space.s),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                  s.other == null
                      ? '${s.group.label} is saved ${s.group.entries.length} times'
                      : '"${s.other!.label}" looks like "${s.group.label}"',
                  style: tt.bodyLarge?.copyWith(color: cs.onTertiaryContainer),
                ),
                Wrap(alignment: WrapAlignment.end, spacing: Space.s, children: [
                  if (s.other != null)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: cs.onTertiaryContainer),
                      onPressed: () => widget.actions.notSame(s.group.keys, s.other!.keys),
                      child: const Text('Not the same'),
                    ),
                  FilledButton.tonal(
                    onPressed: () => confirmMerge(context, s.group, s.other ?? s.group, widget.actions),
                    child: const Text('Merge'),
                  ),
                ]),
              ]),
            ),
      ]),
    );
  }

  Widget _row(BuildContext context, StoreGroup g, List<StoreGroup> all) {
    final cs = Theme.of(context).colorScheme;
    final usage = usageOf(g, widget.txns);
    return Dismissible(
      key: ValueKey(g.keys.join('|')),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Space.m),
        decoration: BoxDecoration(color: cs.error, borderRadius: Radii.small),
        child: Icon(Icons.delete_outline, color: cs.onError),
      ),
      // Swiping is the user's own choice, and Undo brings it back.
      onDismissed: (_) {
        setState(() => _hidden.addAll(g.keys));
        forgetWithUndo(ScaffoldMessenger.of(context), g, widget.actions,
            onUndo: () => mounted ? setState(() => _hidden.removeAll(g.keys)) : null);
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: Space.s),
        child: ListTile(
          minTileHeight: 64,
          leading: CategoryAvatar(g.category),
          title: Text(g.label),
          subtitle: Text([
            g.category.isEmpty ? 'No category' : g.category,
            usage.count == 0 ? 'No receipts yet' : plural(usage.count, 'receipt'),
            if (g.isDuplicate) 'saved ${g.entries.length} times',
          ].join(' · ')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(g, all),
        ),
      ),
    );
  }
}
