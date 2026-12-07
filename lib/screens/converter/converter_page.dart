// Currency converter (the Ledger's Currency tile): From and To rows, a swap button, rates from FxService with their source and date, offline notes, Add as expense, Copy result and Reset; only the last pair and recent currencies are kept, on this phone.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/converter.dart';
import '../../models/currency.dart';
import '../../models/txn.dart';
import '../../services/device_store.dart';
import '../../services/fx_service.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/large_title.dart';
import '../../widgets/sheet.dart';
import '../../widgets/skeleton.dart';
import '../scan/review_page.dart';

/// Device-only keys: the last pair ([from, to]) and the recent currencies (newest first).
const kConverterPairKey = 'converter:pair', kConverterRecentKey = 'converter:recent';

class ConverterPage extends StatefulWidget {
  /// Tests pass a fake service and an in-memory store; the app uses the real ones.
  final FxService? fx;
  final DeviceStore? store;

  /// Opens Add expense with the prefilled draft (tests replace it).
  final void Function(BuildContext context, Txn draft)? onAddExpense;
  const ConverterPage({super.key, this.fx, this.store, this.onAddExpense});

  /// Debounce of the result while typing.
  static const typingDelay = Duration(milliseconds: 300);

  @override
  State<ConverterPage> createState() => _ConverterPageState();
}

class _ConverterPageState extends State<ConverterPage> {
  FxService get _fx => widget.fx ?? FxService.instance;
  DeviceStore get _store => widget.store ?? DeviceStore.instance;

  String _from = 'USD', _to = kHomeCurrency;
  List<String> _recent = const [];
  final _input = TextEditingController();
  double? _amount, _result;
  Timer? _debounce;

  ConverterQuote? _quote;
  bool _loading = true, _noRate = false;
  int _request = 0;
  double _turns = 0; // the swap button's rotation

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final pair = await _store.get<List<dynamic>>(kConverterPairKey);
    final recent = await _store.get<List<dynamic>>(kConverterRecentKey);
    if (!mounted) return;
    setState(() {
      if (pair != null && pair.length == 2 && pair.every((c) => c is String && kCurrencies.containsKey(c))) {
        _from = pair[0] as String;
        _to = pair[1] as String;
      }
      _recent = [for (final c in recent ?? const []) if (c is String && kCurrencies.containsKey(c)) c];
    });
    _loadRate();
  }

  Future<void> _loadRate({bool refresh = false}) async {
    final from = _from, to = _to, request = ++_request;
    setState(() {
      _loading = true;
      _noRate = false;
    });
    final now = DateTime.now();
    final a = await _fx.lookup(from, now, refresh: refresh);
    final b = await _fx.lookup(to, now, refresh: refresh);
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _quote = ConverterQuote.of(from, a, to, b);
      _noRate = _quote == null;
      _recalc();
    });
  }

  void _recalc() {
    final q = _quote;
    _result = q == null || _amount == null ? null : convertAmount(_amount!, q.rate);
  }

  void _typed(String text) {
    _amount = parseAmountInput(text);
    _debounce?.cancel();
    _debounce = Timer(ConverterPage.typingDelay, () {
      if (mounted) setState(_recalc);
    });
    setState(() {}); // the buttons follow at once; the result after the pause
  }

  void _savePair() {
    _store.set(kConverterPairKey, [_from, _to]);
  }

  void _swap() {
    setState(() {
      final from = _from;
      _from = _to;
      _to = from;
      _turns += 0.5;
      _quote = null;
    });
    _savePair();
    _loadRate();
  }

  Future<void> _pick(bool from) async {
    final code = await pickConverterCurrency(context, current: from ? _from : _to, recent: _recent);
    if (code == null || !mounted) return;
    setState(() {
      if (from) {
        if (code == _to) _to = _from; // picking the other side's currency swaps them
        _from = code;
      } else {
        if (code == _from) _from = _to;
        _to = code;
      }
      _recent = addRecent(_recent, code);
      _quote = null;
    });
    _store.set(kConverterRecentKey, _recent);
    _savePair();
    _loadRate();
  }

  void _reset() {
    _debounce?.cancel();
    setState(() {
      _input.clear();
      _amount = _result = null;
    });
  }

  Future<void> _copy() async {
    final r = _result, a = _amount;
    if (r == null || a == null) return;
    await Clipboard.setData(ClipboardData(text: '${formatIn(_from, a)} = ${formatIn(_to, r)}'));
    if (mounted) showSnack(context, 'Copied ${formatIn(_to, r)}');
  }

  /// Add expense, filled in with the foreign side: its amount, the RM amount and the rate with its source and date.
  void _addExpense() {
    final q = _quote, a = _amount, r = _result;
    if (q == null || a == null || r == null) return;
    final code = q.expenseCurrency;
    final now = DateTime.now();
    final Txn draft;
    if (code == null) {
      draft = Txn(store: '', amount: a, date: now, category: 'Others');
    } else {
      final original = code == _from ? a : r;
      final rm = code == _from ? q.fromRm : q.toRm;
      draft = Txn(
        store: '',
        amount: toRinggit(original, rm.rate),
        date: now,
        category: 'Others',
        currency: code,
        originalAmount: original,
        fxRate: rm.rate,
        fxRateDate: rm.date,
        fxRateSource: rm.source,
      );
    }
    (widget.onAddExpense ?? _openAddExpense)(context, draft);
  }

  static void _openAddExpense(BuildContext context, Txn draft) =>
      showKeihiSheet<void>(context, tall: true, builder: (_) => ReviewPage.manual(prefill: draft));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final ready = _quote != null && _amount != null && _amount! > 0 && _result != null;
    return LargeTitlePage(
      title: 'Currency converter',
      subtitle: 'Rates are a guide, not what your bank charges.',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _CurrencyRow(
              label: 'From',
              code: _from,
              onPick: () => _pick(true),
              amount: TextField(
                controller: _input,
                autofocus: false,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [TextInputFormatter.withFunction((o, n) => isAmountInput(n.text) ? n : o)],
                textAlign: TextAlign.end,
                onChanged: _typed,
                style: money(tt.headlineSmall)?.copyWith(fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  hintText: '0.00',
                  labelText: 'Amount in ${currencyMark(_from)}',
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
              ),
            ),
            Center(
              child: IconButton.filledTonal(
                tooltip: 'Swap currencies',
                style: IconButton.styleFrom(minimumSize: const Size.square(48)),
                onPressed: _swap,
                icon: AnimatedRotation(
                  turns: _turns,
                  duration: reduce ? Duration.zero : Motion.medium,
                  curve: Curves.easeOutBack, // a short overshoot, like a spring
                  child: const Icon(Icons.swap_vert_rounded),
                ),
              ),
            ),
            _CurrencyRow(
              label: 'To',
              code: _to,
              onPick: () => _pick(false),
              amount: Semantics(
                container: true,
                liveRegion: true,
                label: ready ? spokenResult(_from, _amount!, _to, _result!) : 'Result',
                excludeSemantics: true,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _result == null ? '0.00' : formatIn(_to, _result!).split(' ').last,
                      style: money(tt.headlineSmall)?.copyWith(
                          fontWeight: FontWeight.w700, color: _result == null ? cs.onSurfaceVariant : cs.onSurface),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.m),
            _rateArea(context),
            const SizedBox(height: Space.l),
            FilledButton.icon(
              onPressed: ready ? _addExpense : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              icon: const Icon(Icons.add),
              label: const Text('Add as expense'),
            ),
            const SizedBox(height: Space.s),
            Row(children: [
              Expanded(
                child: FilledButton.tonalIcon(
                    onPressed: ready ? _copy : null, icon: const Icon(Icons.copy_rounded), label: const Text('Copy result')),
              ),
              const SizedBox(width: Space.s),
              Expanded(
                child: FilledButton.tonalIcon(
                    onPressed: _input.text.isEmpty ? null : _reset,
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: const Text('Reset')),
              ),
            ]),
            const SizedBox(height: Space.m),
            Text('Only the currency and the date are sent to a public exchange-rate service.',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ]),
        ),
      ],
    );
  }

  /// The rate line with its source and date, a note when it came from the cache or offline, and Refresh; a
  /// skeleton while loading; the mascot when there is no rate at all.
  Widget _rateArea(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final q = _quote;
    if (_loading && q == null) {
      return Semantics(container: true, label: 'Getting the exchange rate', child: const LinesSkeleton(lines: 2));
    }
    if (_noRate || q == null) {
      return EmptyState(EmptyKind.offline,
          compact: true,
          message: 'Connect to the internet to get a rate',
          actionLabel: 'Try again',
          actionIcon: Icons.refresh,
          onAction: () => _loadRate(refresh: true));
    }
    final note = switch (q.origin) {
      FxOrigin.offline => 'Offline. Using the rate from ${formatDay(q.date)}',
      FxOrigin.cache when q.fetchedAt != null => 'Last updated ${_ago(q.fetchedAt!)}',
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.xs, Space.s),
      decoration: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: Radii.medium),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rateLine(q.from, q.to, q.rate), style: money(tt.titleMedium)?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(q.sourceLabel, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(q.origin == FxOrigin.offline ? Icons.cloud_off_outlined : Icons.history,
                      size: 16, color: q.origin == FxOrigin.offline ? context.brand.warn : cs.onSurfaceVariant),
                  const SizedBox(width: Space.xs),
                  Flexible(child: Text(note, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                ]),
              ),
          ]),
        ),
        _loading
            ? const SizedBox.square(dimension: 48, child: Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator(strokeWidth: 2)))
            : IconButton(tooltip: 'Refresh rate', onPressed: () => _loadRate(refresh: true), icon: const Icon(Icons.refresh)),
      ]),
    );
  }

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${plural(d.inHours, 'hour')} ago';
    return formatDay(at);
  }
}

/// "From" or "To": the round code badge, the code and name (tap to pick), and the amount.
class _CurrencyRow extends StatelessWidget {
  final String label, code;
  final VoidCallback onPick;
  final Widget amount;
  const _CurrencyRow({required this.label, required this.code, required this.onPick, required this.amount});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final name = code == kHomeCurrency ? 'Malaysian ringgit' : kCurrencies[code]?.name ?? code;
    return Container(
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: Radii.medium),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: Space.xs),
        Row(children: [
          Flexible(
            child: Semantics(
              button: true,
              label: '$label currency: $name. Change',
              excludeSemantics: true,
              child: InkWell(
                onTap: onPick,
                borderRadius: Radii.small,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CodeBadge(code),
                    const SizedBox(width: Space.s),
                    Flexible(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(child: Text(code, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                          Icon(Icons.expand_more, color: cs.onSurfaceVariant),
                        ]),
                        Text(name, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.s),
          Expanded(child: amount),
        ]),
      ]),
    );
  }
}

/// A flag-style badge without images: the code in a tinted circle (RM for ringgit).
class CodeBadge extends StatelessWidget {
  final String code;
  final double size;
  const CodeBadge(this.code, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final home = code == kHomeCurrency;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: home ? cs.secondaryContainer : cs.surfaceContainerHighest, shape: BoxShape.circle),
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(currencyMark(code),
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: size * 0.3,
                    color: home ? cs.onSecondaryContainer : cs.onSurface)),
          ),
        ),
      ),
    );
  }
}

/// The currency picker: a search box, Recent, Popular and every supported currency (MYR always there).
Future<String?> pickConverterCurrency(BuildContext context, {required String current, required List<String> recent}) =>
    showKeihiSheet<String>(context, tall: true, builder: (_) => _CurrencySheet(current: current, recent: recent));

/// The codes in the picker for [query] (code or name, any case): Recent, Popular, then all; with a query one
/// matching list.
List<(String, List<String>)> converterPickerGroups(String query, List<String> recent) {
  final all = kCurrencies.keys.toList(); // includes MYR
  final q = query.trim().toLowerCase();
  if (q.isNotEmpty) {
    final hits = [
      for (final c in all)
        if (c.toLowerCase().contains(q) ||
            (kCurrencies[c]?.name.toLowerCase().contains(q) ?? false) ||
            (c == kHomeCurrency && ('rm'.contains(q) || 'ringgit'.contains(q))))
          c
    ];
    return [('Results', hits)];
  }
  return [
    if (recent.isNotEmpty) ('Recent', recent.where(all.contains).toList()),
    ('Popular', kPopularCurrencies.where(all.contains).toList()),
    ('All currencies', all),
  ];
}

class _CurrencySheet extends StatefulWidget {
  final String current;
  final List<String> recent;
  const _CurrencySheet({required this.current, required this.recent});

  @override
  State<_CurrencySheet> createState() => _CurrencySheetState();
}

class _CurrencySheetState extends State<_CurrencySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final groups = converterPickerGroups(_query, widget.recent);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
        child: TextField(
          autofocus: false,
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search currency or code'),
        ),
      ),
      Expanded(
        child: ListView(children: [
          for (final (title, codes) in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.xs),
              child: Semantics(
                  header: true,
                  child: Text(title.toUpperCase(),
                      style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 0.8))),
            ),
            if (codes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.s),
                child: Text('No currency matches "$_query"', style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              ),
            for (final c in codes)
              ListTile(
                minTileHeight: 56,
                leading: CodeBadge(c),
                title: Text(c, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                subtitle: Text(kCurrencies[c]?.name ?? c),
                trailing: c == widget.current ? Icon(Icons.check, color: cs.primary) : null,
                onTap: () => Navigator.pop(context, c),
              ),
          ],
        ]),
      ),
    ]);
  }
}
