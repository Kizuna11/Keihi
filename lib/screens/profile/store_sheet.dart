// Teach Keihi: one learned store in a sheet: its category (with "Also update N past receipts"), how often it is used, Rename, Merge into... and Forget with Undo.
import 'package:flutter/material.dart';
import '../../memory/store_groups.dart';
import '../../models/txn.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/sheet.dart';

/// What the sheet and the Manage screen change. The app passes [StoreActions.repo]; tests pass fakes.
class StoreActions {
  final Future<void> Function(Map<String, Map<String, dynamic>> byKey) update;
  final Future<void> Function(String key, Map<String, dynamic> update, List<String> delete) merge;
  final Future<Map<String, Map<String, dynamic>>> Function(List<String> keys) forget;
  final Future<void> Function(Map<String, Map<String, dynamic>> saved) restore;
  final Future<void> Function(List<String> txnIds, String category) setCategory;
  final Future<void> Function(List<String> a, List<String> b) notSame;
  const StoreActions(
      {required this.update,
      required this.merge,
      required this.forget,
      required this.restore,
      required this.setCategory,
      required this.notSame});

  static const repo = StoreActions(
    update: Repo.updateStores,
    merge: Repo.mergeStores,
    forget: Repo.forgetStores,
    restore: Repo.restoreStores,
    setCategory: Repo.setCategory,
    notSame: Repo.markNotSame,
  );
}

/// Opens the sheet for [group]. [all] is every store (for Merge into...), [txns] the user's receipts.
Future<void> showStoreSheet(BuildContext context,
        {required StoreGroup group,
        required List<StoreGroup> all,
        required List<Txn> txns,
        required List<String> categories,
        StoreActions actions = StoreActions.repo}) =>
    showKeihiSheet<void>(context,
        tall: true,
        builder: (_) => StoreSheet(group: group, all: all, txns: txns, categories: categories, actions: actions));

/// "Forget this store" with Undo: only the learned memory goes, never a receipt.
Future<void> forgetWithUndo(ScaffoldMessengerState messenger, StoreGroup g, StoreActions actions,
    {VoidCallback? onUndo}) async {
  final saved = await actions.forget(g.keys);
  messenger.showSnackBar(SnackBar(
    content: Text('Forgot ${g.label}. Your receipts are not changed.'),
    action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          onUndo?.call();
          actions.restore(saved);
        }),
  ));
}

/// Asks, then merges [from] into [into]. True when merged.
Future<bool> confirmMerge(BuildContext context, StoreGroup into, StoreGroup from, StoreActions actions) async {
  final same = identical(into, from);
  final ok = await confirmDialog(context,
      title: same ? 'Merge ${into.label}?' : 'Merge ${from.label} into ${into.label}?',
      body: same
          ? '${into.label} is saved ${into.entries.length} times. Keihi will keep one, with every spelling, so it '
              'files this store the same way each time. Your receipts are not changed.'
          : 'Keihi will treat them as one store, ${into.label}, filed under '
              '${into.category.isEmpty ? (from.category.isEmpty ? 'no category yet' : from.category) : into.category}. '
              '"${from.label}" is kept as another spelling. Your receipts are not changed.',
      confirmLabel: 'Merge');
  if (!ok) return false;
  final w = same ? mergeWrites(StoreGroup([into.primary]), StoreGroup(into.entries.skip(1).toList())) : mergeWrites(into, from);
  await actions.merge(w.key, w.update, w.delete);
  return true;
}

class StoreSheet extends StatefulWidget {
  final StoreGroup group;
  final List<StoreGroup> all;
  final List<Txn> txns;
  final List<String> categories;
  final StoreActions actions;
  const StoreSheet(
      {super.key,
      required this.group,
      required this.all,
      required this.txns,
      required this.categories,
      this.actions = StoreActions.repo});

  @override
  State<StoreSheet> createState() => _StoreSheetState();
}

class _StoreSheetState extends State<StoreSheet> {
  late String _category = widget.group.category;
  bool _updatePast = false; // "Also update N past receipts", off by default
  bool _saving = false;

  StoreGroup get g => widget.group;
  bool get _changed => _category != g.category && _category.isNotEmpty;

  Future<void> _saveCategory() async {
    final past = receiptsToRecategorize(g, widget.txns, _category);
    if (_updatePast && past.isNotEmpty) {
      final ok = await confirmDialog(context,
          title: 'Update ${plural(past.length, 'past receipt')}?',
          body: 'Their category changes to $_category. Your totals by category will change too. '
              'Amounts, dates and everything else stay the same.',
          confirmLabel: 'Update');
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await widget.actions.update({for (final k in g.keys) k: {'category': _category}});
    if (_updatePast && past.isNotEmpty) await widget.actions.setCategory([for (final t in past) t.id!], _category);
    navigator.pop();
    messenger.showSnackBar(SnackBar(
        content: Text(_updatePast && past.isNotEmpty
            ? '${g.label} is now $_category, with ${plural(past.length, 'past receipt')}'
            : 'Next time, ${g.label} goes under $_category')));
  }

  Future<void> _rename() async {
    final controller = TextEditingController(text: g.label);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Rename store'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Store name'),
            onSubmitted: (v) => Navigator.pop(c, v),
          ),
          const SizedBox(height: Space.s),
          const Text('The old spelling is kept, so a receipt printed that way still matches.'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: const Text('Rename')),
        ],
      ),
    );
    final n = name?.trim() ?? '';
    if (n.isEmpty || n == g.name || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await widget.actions.update(renameWrites(g, n));
    messenger.showSnackBar(SnackBar(content: Text('Renamed to $n')));
  }

  /// Other stores, likely duplicates of this one first.
  List<StoreGroup> get _mergeTargets {
    final others = widget.all.where((o) => !identical(o, g) && !o.keys.any(g.keys.contains)).toList();
    int closeness(StoreGroup o) => [
          for (final a in g.normNames)
            for (final b in o.normNames) editDistance(a, b)
        ].fold(1 << 20, (m, d) => d < m ? d : m);
    return others..sort((a, b) => closeness(a).compareTo(closeness(b)));
  }

  Future<void> _merge() async {
    final targets = _mergeTargets;
    final into = await showKeihiSheet<StoreGroup>(
      context,
      tall: true,
      builder: (c) => ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
          child: Text('Merge ${g.label} into...', style: Theme.of(c).textTheme.titleLarge),
        ),
        if (targets.isEmpty)
          const Padding(padding: EdgeInsets.all(Space.m), child: Text('There are no other learned stores yet.')),
        for (final (i, o) in targets.indexed)
          ListTile(
            minTileHeight: 56,
            leading: CategoryAvatar(o.category),
            title: Text(o.label),
            subtitle: Text([
              if (i == 0 || g.normNames.any((a) => o.normNames.any((b) => similarNames(a, b)))) 'Likely the same',
              o.category.isEmpty ? 'No category' : o.category,
            ].join(' · ')),
            onTap: () => Navigator.pop(c, o),
          ),
      ]),
    );
    if (into == null || !mounted) return;
    final navigator = Navigator.of(context);
    if (await confirmMerge(context, into, g, widget.actions)) navigator.pop();
  }

  Future<void> _forget() async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await forgetWithUndo(messenger, g, widget.actions);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final usage = usageOf(g, widget.txns);
    final past = receiptsToRecategorize(g, widget.txns, _category);
    final spellings = {for (final e in g.entries) ...namesOf(e)}.where((n) => storeLabel(n) != g.label).toList();
    final categories = [...widget.categories, if (g.category.isNotEmpty && !widget.categories.contains(g.category)) g.category];
    return ListView(padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l), children: [
      Row(children: [
        CategoryAvatar(_category),
        const SizedBox(width: Space.m),
        Expanded(child: Semantics(header: true, child: Text(g.label, style: tt.headlineSmall))),
      ]),
      if (spellings.isNotEmpty) ...[
        const SizedBox(height: Space.xs),
        Text('Also read as: ${spellings.map((s) => '"$s"').join(', ')}',
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      ],
      const SizedBox(height: Space.s),
      Text(
        usage.count == 0
            ? 'Not in any saved receipt yet'
            : 'Used in ${plural(usage.count, 'receipt')}, last seen ${formatDay(usage.last!)}',
        style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
      ),
      const SizedBox(height: Space.l),
      Text('Category', style: tt.titleMedium),
      const SizedBox(height: Space.s),
      Wrap(spacing: Space.s, runSpacing: Space.s, children: [
        for (final c in categories)
          ChoiceChip(
            avatar: CategoryIcon(c),
            label: Text(c),
            selected: _category == c,
            onSelected: (_) => setState(() {
              _category = c;
              _updatePast = false;
            }),
          ),
      ]),
      const SizedBox(height: Space.m),
      Text(
        _category.isEmpty
            ? 'Pick a category, and Keihi files this store under it next time.'
            : 'Next time Keihi sees this store, it will file it under $_category.',
        style: tt.bodyLarge,
      ),
      if (_changed) ...[
        if (past.isNotEmpty)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Also update ${plural(past.length, 'past receipt')}'),
            subtitle: const Text('Off: only the next receipts from this store change.'),
            value: _updatePast,
            onChanged: (v) => setState(() => _updatePast = v),
          ),
        const SizedBox(height: Space.s),
        FilledButton(onPressed: _saving ? null : _saveCategory, child: const Text('Save category')),
      ],
      const SizedBox(height: Space.l),
      const Divider(),
      ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 56,
        leading: const Icon(Icons.edit_outlined),
        title: const Text('Rename'),
        subtitle: const Text('Fix how the name is shown; the old spelling still matches'),
        onTap: _rename,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 56,
        leading: const Icon(Icons.merge_type),
        title: const Text('Merge into...'),
        subtitle: const Text('The same store saved under another name'),
        onTap: _merge,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 56,
        leading: Icon(Icons.delete_outline, color: cs.error),
        title: Text('Forget this store', style: TextStyle(color: cs.error)),
        subtitle: const Text('Only what Keihi learned. Your receipts stay.'),
        onTap: _forget,
      ),
    ]);
  }
}
