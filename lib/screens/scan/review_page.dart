// UC07: Review, edit and save a scanned receipt, add an expense by hand, or edit a saved transaction.
import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../models/currency.dart';
import '../../models/parsed_receipt.dart';
import '../../models/txn.dart';
import '../../services/budget_notify.dart';
import '../../services/device_store.dart';
import '../../services/manual_entry.dart';
import '../../services/receipt_photos.dart';
import '../../services/receipt_validator.dart';
import '../../services/reminders.dart';
import '../../services/repo.dart';
import '../../services/review_flags.dart';
import '../../theme/keihi_theme.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/amount_hero.dart';
import '../../widgets/coin_pop.dart';
import '../../widgets/mascot.dart';
import '../../widgets/receipt_paper.dart';
import 'currency_fields.dart';
import 'item_dialog.dart';
import 'receipt_checks_card.dart';
import 'saved_receipt_card.dart';
import 'review_sections.dart';

/// Used after a scan (from [parsed]), to add an expense by hand ([ReviewPage.manual]) and to edit a saved
/// transaction ([ReviewPage.edit]).
class ReviewPage extends StatefulWidget {
  final ParsedReceipt? parsed;
  final Txn? existing;
  final String rawText;
  final File? image;
  final File? pdf; // UC04 (PDF import): the e-receipt PDF this came from, instead of a photo
  final String? notice; // a message shown at the top, e.g. why a PDF has to be entered by hand
  final String? storeAlias; // the user's earlier correction of parsed.store, if any
  final bool usedPhotoAnyway; // the user chose "Use anyway" on the photo quality dialog
  final bool focusStore; // editing: start in the store name (long press on a row, to fix a merchant quickly)
  /// Saved with a new receipt: 'scan', 'shared' (Share to Keihi), 'manual' or 'recurring'. Editing keeps the
  /// stored one.
  final String source;
  /// Add expense filled in from a monthly bill suggestion (store, amount, date, category, payment).
  final Txn? prefill;

  const ReviewPage(
      {super.key,
      required ParsedReceipt this.parsed,
      required this.rawText,
      this.image,
      this.pdf,
      this.storeAlias,
      this.usedPhotoAnyway = false,
      this.source = 'scan'})
      : existing = null,
        prefill = null,
        notice = null,
        focusStore = false;

  /// Quick manual entry ("Add expense"): the same form, empty, with no AI, OCR or duplicate check.
  /// [pdf] and [notice] are set when an imported PDF couldn't be read by any AI model.
  const ReviewPage.manual({super.key, this.pdf, this.notice, this.prefill, this.source = 'manual'})
      : parsed = null,
        existing = null,
        rawText = '',
        image = null,
        storeAlias = null,
        usedPhotoAnyway = false,
        focusStore = false;

  const ReviewPage.edit(Txn this.existing, {super.key, this.focusStore = false})
      : source = 'scan', // not used: the stored source is kept
        prefill = null,
        parsed = null,
        rawText = '',
        image = null,
        pdf = null,
        notice = null,
        storeAlias = null,
        usedPhotoAnyway = false;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  late final Txn? _existing = widget.existing;
  late final ParsedReceipt? _parsed = widget.parsed;
  bool get _editing => _existing != null;
  bool get _manual => _existing == null && _parsed == null; // a new expense typed in by hand
  /// A manual expense, new or being edited.
  bool get _isManualEntry => _manual || (_existing?.isManual ?? false);

  late final _store =
      TextEditingController(text: _existing?.store ?? widget.storeAlias ?? _parsed?.store ?? widget.prefill?.store ?? '');
  late final _amount = TextEditingController(
      text: formatAmountInput(_existing?.amount ??
          (_foreign && _parsed?.total != null ? _ringgit : _parsed?.total) ??
          widget.prefill?.amount));

  // Another currency: the receipt's currency, its amount and the rate; the Total (RM) is worked out from them.
  late String _currency = _existing?.currency ?? _parsed?.currency ?? kHomeCurrency;
  bool get _foreign => isForeign(_currency);
  late final _original = TextEditingController(
      text: formatAmountInput(_existing?.originalAmount ?? (_foreign ? _parsed?.total : null)));
  late final _rate = TextEditingController(
      text: _existing?.fxRate != null
          ? formatRate(_existing!.fxRate!)
          : (_foreign ? formatRate(startingRate(_currency, null)) : ''));
  late bool _rateConfirmed = _existing?.fxRate != null; // a saved rate was accepted when it was saved
  bool _rateEdited = false;
  double? get _ringgit {
    final o = double.tryParse(_original.text.trim()), r = double.tryParse(_rate.text.trim());
    return o == null || r == null || r <= 0 ? null : toRinggit(o, r);
  }

  static String _rateKey(String code) => 'fxRate:$code';

  /// The last rate used for [_currency] on this phone, unless the user already typed one.
  Future<void> _loadLastRate() async {
    final code = _currency;
    final last = await DeviceStore.instance.get<num>(_rateKey(code));
    if (!mounted || last == null || _rateEdited || code != _currency || _rateConfirmed) return;
    setState(() {
      _rate.text = formatRate(last.toDouble());
      _recompute();
    });
  }

  void _recompute() {
    if (_ringgit case final rm?) _amount.text = formatAmountInput(rm);
  }

  Future<void> _changeCurrency() async {
    final code = await pickCurrency(context, _currency);
    if (code == null || code == _currency || !mounted) return;
    setState(() {
      if (!isForeign(code)) {
        // Back to RM: the amount on the receipt is the RM amount.
        if (_original.text.trim().isNotEmpty) _amount.text = _original.text.trim();
        _original.clear();
        _rate.clear();
      } else {
        if (_original.text.trim().isEmpty) _original.text = _amount.text.trim();
        _rate.text = formatRate(startingRate(code, null));
        _rateConfirmed = false;
        _rateEdited = false;
      }
      _currency = code;
      _recompute();
    });
    if (isForeign(code)) _loadLastRate();
  }
  late final _note = TextEditingController(text: _existing?.note ?? '');
  late DateTime _date = _clampDate(_existing?.date ?? _parsed?.date ?? widget.prefill?.date);
  late String _category = _existing?.category ?? _parsed?.category ?? widget.prefill?.category ?? 'Others';
  late String _payment = _existing?.payment ?? _parsed?.payment ?? widget.prefill?.payment ?? '';
  late bool _needsReview = _existing?.needsReview ?? false;
  late DateTime? _warrantyUntil = _existing?.warrantyUntil; // optional; reminders 7 days before
  String _aiFeedback = ''; // UC06 (AI feedback): 'good', 'bad' or '' (not answered); new scans only
  late final List<TxnItem> _items = List.of(_existing?.items ?? _parsed?.items ?? const <TxnItem>[]);

  List<String> _categories = kCategories; // replaced with the user's list once loaded
  late final Set<String> _extra = {_category}; // AI suggestion or new categories not in the list yet

  /// The scanned photo, or for a saved transaction the photo kept on this phone (null if there is none).
  late File? _photo = widget.image;
  /// For a saved transaction: its receipt copy on this phone (photo or PDF) and which kind, or null.
  (File, ReceiptFileKind)? _saved;

  @override
  void initState() {
    super.initState();
    Repo.categories().then((c) {
      if (mounted) setState(() => _categories = c);
    });
    if (_foreign && !_rateConfirmed) _loadLastRate();
    if (_existing?.id case final id?) {
      ReceiptPhotos.instance.fileFor(Repo.uid, id).then((saved) {
        if (!mounted || saved == null) return;
        setState(() {
          _saved = saved;
          if (saved.$2 == ReceiptFileKind.photo) _photo = saved.$1;
        });
      });
    }
  }

  // showDatePicker asserts initialDate is within [firstDate, lastDate]; OCR can misread years.
  static DateTime _clampDate(DateTime? d) {
    final now = DateTime.now();
    if (d == null || d.isAfter(now) || d.isBefore(DateTime(2020))) return now;
    return d;
  }

  bool get _categoryIsNew => !_categories.contains(_category);

  bool _remembered(String field) => _parsed?.remembered.contains(field) ?? false;

  /// Shows where the scanned total came from. (A total that isn't printed on the receipt is now reported by
  /// the number checks card, which also updates while the user edits the total.)
  String? get _totalHint {
    final p = _parsed;
    if (p == null || p.total == null || !p.totalInText) return null;
    if (p.remembered.contains('total')) return 'Read from: "${p.totalLabel}", the row you used last time at this store';
    return p.totalLabel.isEmpty ? null : 'Read from: "${p.totalLabel}"';
  }

  /// Number checks on what is on screen now (edited total and items), against the receipt text.
  List<ReceiptWarning> get _warnings {
    final parsed = _parsed, existing = _existing;
    final current = ParsedReceipt(
      // In another currency the receipt's numbers are in that currency.
      total: double.tryParse((_foreign ? _original : _amount).text.trim()),
      items: _items,
      serviceCharge: existing != null ? existing.serviceCharge : parsed?.serviceCharge,
      discount: existing != null ? existing.discount : parsed?.discount,
      fromAi: parsed?.fromAi ?? false,
    );
    return validateReceipt(current,
        ocrText: existing?.rawText ?? widget.rawText, aiTotal: parsed != null && parsed.fromAi ? parsed.total : null);
  }

  /// What the paper receipt shows while editing: the saved transaction with the values on screen now.
  Txn get _preview {
    final e = _existing!;
    final amount = (_foreign ? _ringgit : double.tryParse(_amount.text.trim())) ?? e.amount;
    return Txn(
      id: e.id,
      store: _store.text.trim(),
      amount: amount,
      date: _date,
      category: _category,
      payment: _payment,
      serviceCharge: e.serviceCharge,
      discount: e.discount,
      items: _items,
      source: e.source,
      note: _note.text.trim(),
      warrantyUntil: _warrantyUntil,
      currency: _foreign ? _currency : kHomeCurrency,
      originalAmount: _foreign ? double.tryParse(_original.text.trim()) : null,
      fxRate: _foreign ? double.tryParse(_rate.text.trim()) : null,
    );
  }

  /// UC07 (needs review): whether to offer "Save and check later" (see offerCheckLater).
  bool get _offerCheckLater {
    final p = _parsed;
    return offerCheckLater(
        isNewScan: p != null,
        hasWarnings: p != null && _warnings.isNotEmpty,
        fromFallback: p != null && !p.fromAi,
        usedPhotoAnyway: widget.usedPhotoAnyway);
  }

  Future<void> _markChecked() async {
    setState(() => _needsReview = false);
    Repo.setNeedsReview(_existing!.id!, false); // not awaited: syncs when online
    showSnack(context, 'Marked as checked');
  }

  /// [checkLater]: "Save and check later", which flags the new transaction for review.
  Future<void> _save({bool checkLater = false}) async {
    if (_isManualEntry) {
      final error = validateManualEntry(amount: _amount.text, name: _store.text);
      if (error != null) {
        showSnack(context, error);
        return;
      }
    }
    if (_foreign && _ringgit == null) {
      showSnack(context, 'Enter the amount on the receipt and the rate');
      return;
    }
    final amount = _foreign ? _ringgit : double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      showSnack(context, 'Enter a valid amount');
      return;
    }
    final existing = _existing;
    final t = Txn(
      id: existing?.id,
      store: _store.text.trim(),
      amount: amount,
      date: DateTime(_date.year, _date.month, _date.day),
      category: _category,
      rawText: existing?.rawText ?? widget.rawText,
      payment: _payment,
      // Not shown on screen any more, but kept: the receipt number powers the duplicate check.
      receiptNo: existing?.receiptNo ?? _parsed?.receiptNo ?? '',
      serviceCharge: existing != null ? existing.serviceCharge : _parsed?.serviceCharge,
      discount: existing != null ? existing.discount : _parsed?.discount,
      items: _items,
      source: existing?.source ?? widget.source,
      note: _note.text.trim(),
      needsReview: _editing ? _needsReview : checkLater,
      aiFeedback: existing?.aiFeedback ?? _aiFeedback,
      aiSource: existing?.aiSource ?? _parsed?.source ?? '',
      warrantyUntil: _warrantyUntil,
      currency: _foreign ? _currency : kHomeCurrency,
      originalAmount: _foreign ? double.tryParse(_original.text.trim()) : null,
      fxRate: _foreign ? double.tryParse(_rate.text.trim()) : null,
    );
    // The last rate per currency is remembered on this phone (no rates are fetched from the internet).
    if (t.isForeign && t.fxRate != null) DeviceStore.instance.set(_rateKey(t.currency), t.fxRate);
    // A manual expense has no receipt, so it skips the duplicate check.
    if (!_editing && !_manual && await Repo.isDuplicate(t)) {
      if (!mounted) return;
      final ok = await confirmDialog(context,
          title: 'Possible duplicate',
          body: t.receiptNo.isNotEmpty
              ? 'A receipt from this store with the same receipt number is already saved. Save anyway?'
              : 'A transaction with the same store, date and amount exists. Save anyway?',
          confirmLabel: 'Save');
      if (!ok) return;
    }
    if (_categoryIsNew) Repo.addCategory(_category);
    // Learn from what was saved, so the next receipt from this store is filled in the same way.
    // Manual entries are skipped: their name may be an item, not a store.
    if (t.store.isNotEmpty && !t.isManual) Repo.remember(t, detected: _parsed?.store ?? '');
    // Not awaited: Firestore's local cache updates at once and syncs when online (UC08 exception flow).
    if (_editing) {
      Repo.update(t);
      // Not awaited: a reminder never holds up saving.
      if (t.warrantyUntil != null || existing!.warrantyUntil != null) Reminders.instance.warranty(t);
    } else {
      // The id is known as soon as the transaction is in Firestore's local cache (it syncs later, also offline).
      final id = Repo.add(t);
      if (t.warrantyUntil != null) Reminders.instance.warranty(t.withId(id));
      // Keep a copy of the receipt on this phone only, as proof for tax relief claims: a smaller copy of the
      // photo, or the imported PDF itself. Not awaited, and a failed copy never fails the save.
      if (widget.image case final photo?) {
        ReceiptPhotos.instance.save(Repo.uid, id, photo);
      } else if (widget.pdf case final pdf?) {
        ReceiptPhotos.instance.savePdf(Repo.uid, id, pdf);
      }
    }
    // Budget alerts as notifications, after the save and never in its way.
    checkBudgetAlertsAfterSave();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // The save has started: the coin flies to the month total on top of everything while this page closes.
    CoinPop.launch(context);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Row(children: [
        const Mascot(size: 32, expression: MascotExpression.happy),
        const SizedBox(width: Space.m),
        Expanded(child: Text(_editing ? 'Changes saved' : 'Saved')),
      ]),
    ));
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, title: 'Delete transaction?', confirmLabel: 'Delete', destructive: true)) return;
    Repo.remove(_existing!.id!);
    ReceiptPhotos.instance.delete(Repo.uid, _existing.id!);
    Reminders.instance.cancelWarranty(_existing.id!);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _newCategory() async {
    final c = await askCategory(context, [..._categories, ..._extra]);
    if (c != null) {
      setState(() {
        _extra.add(c);
        _category = c;
      });
    }
  }

  /// Add ([index] null) or edit one line item.
  Future<void> _editItem([int? index]) async {
    final item = await showItemDialog(context, index == null ? null : _items[index]);
    if (item == null) return;
    setState(() => index == null ? _items.add(item) : _items[index] = item);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final parsed = _parsed;
    // No receipt to check a manual expense against.
    final warnings = _isManualEntry ? const <ReceiptWarning>[] : _warnings;
    // Everything to look at before saving, in one place.
    final checks = <Widget>[
      if (widget.notice case final notice?) NoticeBanner(notice),
      if (widget.pdf != null && parsed != null)
        const NoticeBanner('Read from a PDF file. Check the details against the PDF before saving.',
            icon: Icons.picture_as_pdf_outlined),
      if (parsed != null)
        AiBanner(fromAi: parsed.fromAi, source: parsed.source, aiBusy: parsed.aiBusy, aiError: parsed.aiError),
      // UC06 (AI feedback): optional, never blocks saving.
      if (parsed != null && parsed.fromAi)
        AiFeedbackRow(value: _aiFeedback, onChanged: (v) => setState(() => _aiFeedback = v)),
      if (warnings.isNotEmpty)
        ReceiptChecksCard(
          warnings: warnings,
          currentTotal: double.tryParse((_foreign ? _original : _amount).text.trim()),
          onPickTotal: (v) => setState(() {
            if (_foreign) {
              _original.text = formatAmountInput(v);
              _recompute();
            } else {
              _amount.text = formatAmountInput(v);
            }
          }),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Transaction' : (_manual ? 'Add expense' : 'Review Receipt')),
        actions: [
          if (_editing) IconButton(onPressed: _delete, tooltip: 'Delete', icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.l), children: [
        if (_editing && _needsReview) ...[
          NeedsReviewBanner(onMarkChecked: _markChecked),
          const SizedBox(height: Space.m),
        ],
        // A saved receipt first shows as paper, following the edits below as they are typed.
        if (_editing) ...[
          ListenableBuilder(
            listenable: Listenable.merge([_store, _amount, _original, _rate, _note]),
            builder: (c, _) => ReceiptPaper(_preview),
          ),
          const SizedBox(height: Space.l),
          Semantics(
            header: true,
            child: Text('Edit details', style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: Space.s),
        ],
        if (_photo case final photo?) ...[ReceiptPhoto(photo), const SizedBox(height: Space.m)],
        if (_saved case (final file, final kind)) SavedReceiptCard(file: file, kind: kind),
        _amountField(context),
        if (_foreign) ...[
          const SizedBox(height: Space.m),
          CurrencyPanel(
            code: _currency,
            original: _original,
            rate: _rate,
            rateConfirmed: _rateConfirmed,
            onChangeCurrency: _changeCurrency,
            onConfirmRate: () => setState(() => _rateConfirmed = true),
            onChanged: () => setState(_recompute),
            onRateChanged: () => setState(() {
              _rateEdited = _rateConfirmed = true;
              _recompute();
            }),
          ),
        ] else
          OtherCurrencyButton(onPressed: _changeCurrency),
        const SizedBox(height: Space.m),
        if (checks.isNotEmpty)
          ChecksPanel(
            // Open when something needs a look: a number warning, a failed AI read or a notice.
            initiallyOpen: warnings.isNotEmpty || (parsed != null && !parsed.fromAi) || widget.notice != null,
            summary: warnings.isEmpty ? null : plural(warnings.length, 'warning'),
            children: checks,
          ),
        ReviewGroup(title: 'Store and date', children: _detailFields()),
        ReviewGroup(title: 'Payment method', children: [
          if (_remembered('payment'))
            const RememberedNote(text: 'Not printed on this receipt, so using how you paid last time.'),
          PaymentPicker(selected: _payment, onChanged: (k) => setState(() => _payment = k)),
        ]),
        ReviewGroup(title: 'Category', children: [
          if (_remembered('category')) const RememberedNote(),
          if (parsed != null && _categoryIsNew && _category == parsed.category && !_remembered('category'))
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Text('AI suggested a new category "$_category". Keep it or pick another.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            ),
          CategoryPicker(
            categories: [..._categories, ..._extra.where((c) => !_categories.contains(c))],
            selected: _category,
            aiCategory: parsed != null && !_categories.contains(parsed.category) ? parsed.category : null,
            onSelected: (k) => setState(() => _category = k),
            onNew: _newCategory,
          ),
        ]),
        ReviewGroup(
          title: 'Items (${_items.length})',
          trailing: TextButton.icon(
              onPressed: () => _editItem(), icon: const Icon(Icons.add, size: 18), label: const Text('Add')),
          children: [
            ItemList(items: _items, onEdit: _editItem, onRemove: (i) => setState(() => _items.removeAt(i))),
          ],
        ),
        if (_items.isNotEmpty)
          ReviewGroup(
              title: 'Tax relief',
              children: [ReliefSummary(items: _items, reliefRemembered: _remembered('relief'))]),
        ReviewGroup(title: 'Warranty or return until', children: [
          WarrantyPicker(
            purchased: _date,
            until: _warrantyUntil,
            onChanged: (d) {
              setState(() => _warrantyUntil = d);
              if (d != null) Reminders.instance.askPermission(); // Android 13+ asks once
            },
          ),
        ]),
      ]),
      // One full-width Save, always in reach; the other choices under it.
      bottomNavigationBar: _SaveBar(
        saveLabel: _editing ? 'Save changes' : 'Save',
        onSave: _save,
        onCheckLater: _offerCheckLater ? () => _save(checkLater: true) : null,
        cancelLabel: _editing ? 'Cancel' : 'Discard',
      ),
    );
  }

  /// The total as a large editable number: the value the user most needs to get right.
  Widget _amountField(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // A saved transaction's amount flies here from its row in the list (see AmountHero).
    return AmountHero(
      id: _existing?.id,
      amount: _existing?.amount ?? 0,
      child: TextField(
        controller: _amount,
        // In another currency it is worked out from the amount on the receipt and the rate.
        readOnly: _foreign,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}), // re-run the number checks
        style: money(tt.displaySmall),
        decoration: InputDecoration(
          labelText: 'Total',
          labelStyle: tt.titleMedium?.copyWith(color: cs.onSurfaceVariant),
          prefixText: 'RM ',
          prefixStyle: money(tt.headlineSmall)?.copyWith(color: cs.onSurfaceVariant),
          helperText: _foreign ? 'In RM, from the amount on the receipt and the rate below' : _totalHint,
          helperMaxLines: 3,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: Space.s),
          border: const UnderlineInputBorder(),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: cs.outlineVariant)),
          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: cs.primary, width: 2)),
        )),
    );
  }

  /// Store name, date and note fields.
  List<Widget> _detailFields() {
    return [
      TextField(
          controller: _store,
          autofocus: widget.focusStore,
          decoration: InputDecoration(
              labelText: _isManualEntry ? 'Store or item name' : 'Store name',
              prefixIcon: const Icon(Icons.storefront),
              helperText: widget.storeAlias != null ? 'Using the name you saved for this store' : null)),
      const SizedBox(height: Space.m),
      InkWell(
        borderRadius: Radii.small,
        onTap: _pickDate,
        child: InputDecorator(
          decoration: const InputDecoration(labelText: 'Date', prefixIcon: Icon(Icons.calendar_today)),
          child: Text(formatDay(_date)),
        ),
      ),
      const SizedBox(height: Space.m),
      TextField(
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Note (optional)', prefixIcon: Icon(Icons.notes))),
    ];
  }
}

/// Pinned at the bottom of the review screen: Save across the full width, then Discard / Cancel and, when
/// offered, "Save and check later".
class _SaveBar extends StatelessWidget {
  final String saveLabel, cancelLabel;
  final VoidCallback onSave;
  final VoidCallback? onCheckLater;
  const _SaveBar({required this.saveLabel, required this.onSave, required this.onCheckLater, required this.cancelLabel});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final checkLater = onCheckLater;
    return DecoratedBox(
      decoration: BoxDecoration(color: cs.surface, border: Border(top: BorderSide(color: cs.outlineVariant))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // The save coin starts here (see CoinPop).
            CoinTarget(
                slot: CoinSlot.source,
                child: FilledButton.icon(onPressed: onSave, icon: const Icon(Icons.check), label: Text(saveLabel))),
            const SizedBox(height: Space.xs),
            OverflowBar(
              alignment: checkLater == null ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.center,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(cancelLabel)),
                if (checkLater != null)
                  OutlinedButton.icon(
                      onPressed: checkLater,
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Save and check later')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}
