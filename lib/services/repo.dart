// All Firestore and Firebase Auth account access: transactions, profile, categories and learned stores.
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../memory/store_memory.dart';
import '../models/constants.dart';
import '../models/relief.dart';
import '../models/txn.dart';
import 'receipt_photos.dart';

/// UC08 + UC09: Firestore at users/{uid} and users/{uid}/transactions/{id}.
class Repo {
  static final _db = FirebaseFirestore.instance;
  static String get uid => FirebaseAuth.instance.currentUser!.uid;
  static DocumentReference<Map<String, dynamic>> get _profile => _db.collection('users').doc(uid);
  static CollectionReference<Map<String, dynamic>> get _txns => _profile.collection('transactions');

  static Stream<List<Txn>> txns() =>
      _txns.orderBy('date', descending: true).snapshots().map((s) => s.docs.map(Txn.fromDoc).toList());

  /// Saves a new transaction and returns its id at once (the write itself syncs in the background, also
  /// offline). A [Txn] that already has an id (Undo after a swipe) is put back under the same id, so its kept
  /// photo still matches.
  static String add(Txn t) {
    final ref = t.id == null ? _txns.doc() : _txns.doc(t.id);
    unawaited(ref.set({...t.toMap(), 'createdAt': FieldValue.serverTimestamp()}));
    return ref.id;
  }
  // 'tax' (SST) and 'rawText' (the receipt's OCR text, dropped for privacy) are no longer recorded; remove them
  // from older transactions when they are edited.
  static Future<void> update(Txn t) => _txns.doc(t.id).update({
        ...t.toMap(),
        'tax': FieldValue.delete(),
        'rawText': FieldValue.delete(),
        // A cleared warranty date is removed, not left behind.
        if (t.warrantyUntil == null) 'warrantyUntil': FieldValue.delete(),
        // Changed back to RM: the original amount and rate go too.
        if (!t.isForeign) ...{
          'currency': FieldValue.delete(),
          'originalAmount': FieldValue.delete(),
          'fxRate': FieldValue.delete(),
        },
      });
  static Future<void> remove(String id) => _txns.doc(id).delete();
  /// UC07 (needs review): "Mark as checked" sets it to false.
  static Future<void> setNeedsReview(String id, bool value) => _txns.doc(id).update({'needsReview': value});

  /// Built-in categories followed by the user's own (profile `customCategories`).
  static List<String> categoriesOf(Map<String, dynamic>? profile) => [
        ...kCategories,
        for (final c in (profile?['customCategories'] as List?) ?? const [])
          if (!kCategories.contains(c)) c as String,
      ];
  static Future<List<String>> categories() async => categoriesOf(await profile().first);
  static Future<void> addCategory(String c) =>
      saveProfile({'customCategories': FieldValue.arrayUnion([c])});
  static Future<void> removeCategory(String c) =>
      saveProfile({'customCategories': FieldValue.arrayRemove([c])});

  /// What the app learned per store from saved receipts, at users/{uid}/stores/{storeKey(detected)}.
  /// See StoreMemory in memory.dart.
  static CollectionReference<Map<String, dynamic>> get _stores => _profile.collection('stores');

  /// Matches "99 SPEED MART" and "99 Speed Mart." to the same alias.
  static String storeKey(String name) {
    final k = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return k.length > 100 ? k.substring(0, 100) : k;
  }

  /// Store key → memory. Empty if offline with no cache.
  static Future<Map<String, StoreMemory>> storeMemories() async {
    try {
      final q = await _stores.get();
      return {for (final d in q.docs) d.id: StoreMemory.fromMap(d.id, d.data())};
    } catch (_) {
      return {};
    }
  }

  static Stream<List<StoreMemory>> storeMemoriesStream() => _stores.snapshots().map((s) =>
      [for (final d in s.docs) StoreMemory.fromMap(d.id, d.data())]..sort((a, b) => a.name.compareTo(b.name)));

  /// The memory for a store, by the name Gemini detected or by the user's corrected name.
  static StoreMemory? memoryFor(Map<String, StoreMemory> memories, String store) {
    final k = storeKey(store);
    if (k.isEmpty) return null;
    return memories[k] ?? memories.values.where((m) => m.to.isNotEmpty && storeKey(m.to) == k).firstOrNull;
  }

  /// Learns from a saved receipt: the store name, category, payment, which row held the total and the item tax
  /// relief choices. [detected] is the store name Gemini read (empty when editing a saved transaction).
  static Future<void> remember(Txn t, {String detected = ''}) async {
    var key = storeKey(detected.isNotEmpty ? detected : t.store);
    var from = detected;
    if (detected.isEmpty) {
      // Editing: find the memory this store's name came from, if any.
      try {
        final q = await _stores.where('to', isEqualTo: t.store).limit(1).get();
        if (q.docs.isNotEmpty) {
          key = q.docs.first.id;
          from = (q.docs.first.data()['from'] ?? '') as String;
        }
      } catch (_) {}
      if (from.isEmpty) from = t.store;
    }
    if (key.isEmpty) return;
    final label = totalLabelFor(t.rawText, t.amount);
    await _stores.doc(key).set({
      'from': from,
      'to': t.store == from ? '' : t.store,
      'category': t.category,
      if (t.payment.isNotEmpty) 'payment': t.payment,
      'totalLabel': ?label,
      // Merged into the existing map, so items from earlier receipts are kept.
      'items': {
        for (final i in t.items.take(40))
          if (itemKey(i.name).isNotEmpty) itemKey(i.name): {'n': i.name, 'r': i.relief},
      },
      if (detected.isNotEmpty) 'scans': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> forgetStore(String key) => _stores.doc(key).delete();

  static Future<void> forgetAllStores() async {
    final batch = _db.batch();
    for (final d in (await _stores.get()).docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  /// Same store + receipt number is a duplicate; without a receipt number, same store + date + amount.
  static Future<bool> isDuplicate(Txn t) async {
    final byStore = _txns.where('store', isEqualTo: t.store);
    final q = await (t.receiptNo.isNotEmpty
            ? byStore.where('receiptNo', isEqualTo: t.receiptNo)
            : byStore
                .where('amount', isEqualTo: t.amount)
                .where('date', isEqualTo: Timestamp.fromDate(t.date)))
        .limit(1)
        .get();
    return q.docs.isNotEmpty;
  }

  /// Play policy: users must be able to delete their account and data in-app.
  /// Throws FirebaseAuthException 'requires-recent-login' if the sign-in is old.
  static Future<void> deleteAccount() async {
    final batch = _db.batch();
    for (final d in [
      ...(await _txns.get()).docs,
      ...(await _stores.get()).docs,
      ...(await _profile.collection('insights').get()).docs,
      ...(await _recurringDismissed.get()).docs,
    ]) {
      batch.delete(d.reference);
    }
    batch.delete(_profile);
    await batch.commit();
    await ReceiptPhotos.instance.deleteAll(uid); // the photos kept on this phone
    await FirebaseAuth.instance.currentUser!.delete();
  }

  /// Relief rules loaded from Firestore, by year. Only a successful load is kept, so after an offline start
  /// the next call tries again.
  static final _reliefCache = <int, ReliefRules>{};

  /// UC06: the tax relief rules for [year] from reliefs/{year} (read-only for users, see firestore.rules).
  /// Read once and kept in memory. Falls back to the built-in list when offline with no cached copy, when the
  /// document is missing or malformed, or on any error; never throws. For the current year it also sets
  /// [ReliefRules.current], which the matcher, the item dialog and the relief page use.
  static Future<ReliefRules> loadReliefs(int year) async {
    var rules = _reliefCache[year];
    if (rules == null) {
      try {
        final doc = await _db.collection('reliefs').doc('$year').get().timeout(const Duration(seconds: 10));
        rules = ReliefRules.fromDoc(year, doc.data());
      } catch (_) {}
      if (rules != null) _reliefCache[year] = rules;
    }
    rules ??= ReliefRules.defaults;
    if (year == kReliefYear) ReliefRules.current = rules;
    return rules;
  }

  static Stream<Map<String, dynamic>> profile() => _profile.snapshots().map((d) => d.data() ?? {});
  static Future<void> saveProfile(Map<String, dynamic> m) => _profile.set(m, SetOptions(merge: true));

  /// Category budgets (optional `categoryBudgets`, category -> RM) and the overall `monthlyBudget`. The map is
  /// replaced as a whole (mergeFields), so a budget that was cleared is really removed.
  static Future<void> saveBudgets(double monthly, Map<String, double> byCategory) => _profile.set(
      {'monthlyBudget': monthly, 'categoryBudgets': byCategory},
      SetOptions(mergeFields: ['monthlyBudget', 'categoryBudgets']));

  /// Monthly insight text cache, users/{uid}/insights/{yyyy-MM} (see insights.dart). Null if there is none.
  static Future<Map<String, dynamic>?> readInsight(String month) async =>
      (await _profile.collection('insights').doc(month).get()).data();
  static Future<void> writeInsight(String month, Map<String, dynamic> m) =>
      _profile.collection('insights').doc(month).set(m);

  /// Recurring bill suggestions the user closed for a month (`snoozedMonth`) or marked "Not recurring"
  /// (`notRecurring`), at users/{uid}/recurringDismissed/{storeKey}.
  static CollectionReference<Map<String, dynamic>> get _recurringDismissed => _profile.collection('recurringDismissed');

  static Stream<Map<String, Map<String, dynamic>>> recurringDismissed() =>
      _recurringDismissed.snapshots().map((s) => {for (final d in s.docs) d.id: d.data()});

  /// [month] closes it for that month only; without it, the store is "Not recurring" for good.
  static Future<void> dismissRecurring(String key, {String? month}) => _recurringDismissed.doc(key).set(
      month == null ? {'notRecurring': true, 'at': FieldValue.serverTimestamp()} : {'snoozedMonth': month},
      SetOptions(merge: true));

  /// Undo of "Not recurring".
  static Future<void> undoDismissRecurring(String key) =>
      _recurringDismissed.doc(key).update({'notRecurring': FieldValue.delete()});

  /// Closes a category's budget alert for this month at [threshold] (optional `budgetAlertsDismissed`).
  static Future<void> dismissBudgetAlert(String month, String category, int threshold) => saveProfile({
        'budgetAlertsDismissed': {
          month: {category: threshold}
        }
      });

  /// Privacy: removes the receipt OCR text that older versions saved on each transaction. Runs once per account
  /// (profile `rawTextCleared`); errors are ignored, so it is simply tried again next time.
  static Future<void> clearOldReceiptText() async {
    try {
      if ((await _profile.get()).data()?['rawTextCleared'] == true) return;
      final old = (await _txns.get()).docs.where((d) => d.data().containsKey('rawText')).toList();
      for (var i = 0; i < old.length; i += 400) {
        final batch = _db.batch(); // a batch holds at most 500 writes
        for (final d in old.skip(i).take(400)) {
          batch.update(d.reference, {'rawText': FieldValue.delete()});
        }
        await batch.commit();
      }
      await saveProfile({'rawTextCleared': true});
    } catch (_) {}
  }
}
