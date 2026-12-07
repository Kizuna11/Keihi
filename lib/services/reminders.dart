// Local notifications (flutter_local_notifications): warranty reminders 7 days before the end date, budget alerts and monthly bill reminders. Nothing leaves the phone.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/budgets.dart';
import '../models/txn.dart';
import 'device_store.dart';
import 'recurring.dart';

/// What the app needs from the notification plugin; tests pass a fake.
abstract class NotificationBackend {
  Future<void> init();
  Future<bool> requestPermission();
  Future<void> showNow(int id, String title, String body);
  Future<void> scheduleAt(int id, DateTime when, String title, String body);
  /// Every month on [first]'s day of the month and time, starting at [first].
  Future<void> scheduleMonthly(int id, DateTime first, String title, String body);
  Future<void> cancel(int id);
  Future<List<int>> pendingIds();
  Future<void> cancelAll();
}

/// Warranty reminders use ids in this range (one per receipt); budget alerts and monthly bills have their own.
const kWarrantyIdBase = 0x10000000, kBudgetIdBase = 0x20000000, kMonthlyIdBase = 0x30000000;

int _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h & 0x0FFFFFFF;
}

/// A stable id for a receipt's reminder (FNV-1a of its Firestore id, in the warranty range).
int warrantyIdOf(String txnId) => kWarrantyIdBase | _fnv(txnId);

bool isWarrantyId(int id) => id & 0xF0000000 == kWarrantyIdBase;

/// A stable id for a store's monthly bill reminder.
int monthlyIdOf(String storeKey) => kMonthlyIdBase | _fnv(storeKey);

bool isMonthlyId(int id) => id & 0xF0000000 == kMonthlyIdBase;

/// The reminder's day: a bill on the 29th to 31st is reminded on the 28th, so it comes every month.
int monthlyReminderDay(int day) => day.clamp(1, 28);

/// The first monthly reminder: 9:00 on that day of this month, or of next month when that has passed.
DateTime monthlyReminderStart(int day, DateTime now) {
  final d = monthlyReminderDay(day);
  final at = DateTime(now.year, now.month, d, 9);
  return at.isAfter(now) ? at : DateTime(now.year, now.month + 1, d, 9);
}

/// 9:00 in the morning, 7 days before the warranty ends. Null when that time has passed.
DateTime? warrantyReminderTime(DateTime until, DateTime now) {
  final d = until.subtract(const Duration(days: 7));
  final at = DateTime(d.year, d.month, d.day, 9);
  return at.isAfter(now) ? at : null;
}

class Reminders {
  Reminders(this._backend, {DeviceStore? store}) : _store = store ?? DeviceStore.instance;
  final NotificationBackend _backend;
  final DeviceStore _store;
  Future<void>? _ready;

  static Reminders instance = Reminders(PluginBackend());

  Future<void> _init() => _ready ??= _backend.init().catchError((Object e) => debugPrint('Notifications: $e'));

  /// Asks for permission (Android 13+) the first time a reminder is set up. False if the user declines.
  Future<bool> askPermission() async {
    await _init();
    try {
      return await _backend.requestPermission();
    } catch (_) {
      return false;
    }
  }

  /// Schedules (or replaces) [t]'s warranty reminder, or cancels it when there is no future reminder.
  Future<void> warranty(Txn t, {DateTime? now}) async {
    final id = t.id;
    if (id == null) return;
    await _init();
    try {
      await _backend.cancel(warrantyIdOf(id));
      final until = t.warrantyUntil;
      final at = until == null ? null : warrantyReminderTime(until, now ?? DateTime.now());
      if (until == null || at == null) return;
      await _backend.scheduleAt(warrantyIdOf(id), at, 'Warranty ends in 7 days',
          '${t.store.isEmpty ? 'A receipt' : t.store}: the warranty or return period ends on ${until.day}/${until.month}/${until.year}.');
    } catch (e) {
      debugPrint('Warranty reminder: $e');
    }
  }

  /// The receipt was deleted, or its date cleared.
  Future<void> cancelWarranty(String txnId) async {
    await _init();
    try {
      await _backend.cancel(warrantyIdOf(txnId));
    } catch (_) {}
  }

  /// After sign-in: the signed-in account's reminders only. Others (another account's, deleted receipts) go.
  Future<void> syncWarranties(List<Txn> txns, {DateTime? now}) async {
    await _init();
    try {
      final keep = {for (final t in txns) if (t.id != null && t.warrantyUntil != null) warrantyIdOf(t.id!)};
      for (final id in await _backend.pendingIds()) {
        if (isWarrantyId(id) && !keep.contains(id)) await _backend.cancel(id);
      }
    } catch (_) {}
    for (final t in txns) {
      if (t.warrantyUntil != null) await warranty(t, now: now);
    }
  }

  /// Logging out: nothing of this account stays scheduled on the phone.
  Future<void> clearAll() async {
    await _init();
    try {
      await _backend.cancelAll();
    } catch (_) {}
  }

  static String _monthlyKey(String uid) => 'monthlyReminders:$uid';

  Future<Map<String, dynamic>> _monthly(String uid) async =>
      Map.of(await _store.get<Map<String, dynamic>>(_monthlyKey(uid)) ?? const {});

  /// True when this account has a monthly reminder for the store on this phone.
  Future<bool> hasMonthly(String uid, String storeKey) async => (await _monthly(uid)).containsKey(storeKey);

  /// "Remind me monthly" on a recurring bill: on its day each month, on this phone (kept per account).
  Future<void> remindMonthly(String uid, RecurringBill b, {DateTime? now}) async {
    final all = await _monthly(uid)..[b.key] = {'store': b.store, 'amount': b.amount, 'day': b.day};
    await _store.set(_monthlyKey(uid), all);
    await _scheduleMonthly(b.key, b.store, b.amount, b.day, now ?? DateTime.now());
  }

  Future<void> stopMonthly(String uid, String storeKey) async {
    final all = await _monthly(uid)..remove(storeKey);
    await _store.set(_monthlyKey(uid), all.isEmpty ? null : all);
    await _init();
    try {
      await _backend.cancel(monthlyIdOf(storeKey));
    } catch (_) {}
  }

  /// After sign-in: this account's monthly reminders are put back (logging out cleared them all), others go.
  Future<void> syncMonthly(String uid, {DateTime? now}) async {
    final all = await _monthly(uid);
    await _init();
    try {
      final keep = {for (final k in all.keys) monthlyIdOf(k)};
      for (final id in await _backend.pendingIds()) {
        if (isMonthlyId(id) && !keep.contains(id)) await _backend.cancel(id);
      }
    } catch (_) {}
    for (final MapEntry(:key, :value) in all.entries) {
      if (value is! Map) continue;
      await _scheduleMonthly(key, '${value['store'] ?? ''}', ((value['amount'] as num?) ?? 0).toDouble(),
          ((value['day'] as num?) ?? 1).toInt(), now ?? DateTime.now());
    }
  }

  Future<void> _scheduleMonthly(String key, String store, double amount, int day, DateTime now) async {
    await _init();
    try {
      await _backend.cancel(monthlyIdOf(key));
      await _backend.scheduleMonthly(monthlyIdOf(key), monthlyReminderStart(day, now), 'Monthly bill: $store',
          'About RM ${amount.toStringAsFixed(2)} is usually paid around now. Add it in Keihi once it is paid.');
    } catch (e) {
      debugPrint('Monthly reminder: $e');
    }
  }

  /// A budget alert as a notification, once per account, month, category and threshold on this phone.
  Future<void> budgetAlert(String uid, DateTime month, BudgetAlert a) async {
    final key = 'budgetNotified:$uid:${monthKey(month)}:${a.category}:${a.threshold}';
    if (await _store.get<bool>(key) == true) return;
    await _store.set(key, true);
    await _init();
    try {
      await _backend.showNow(kBudgetIdBase | (a.category.hashCode & 0xFFFF), a.threshold >= 100 ? '${a.category} budget used up' : '${a.category} budget at ${a.percent}%',
          'RM ${a.spent.toStringAsFixed(2)} of RM ${a.limit.toStringAsFixed(2)} this month.');
    } catch (_) {}
  }
}

/// The real plugin. Times are scheduled as an exact instant in UTC, so no time zone database lookup is needed.
class PluginBackend implements NotificationBackend {
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'Reminders',
        channelDescription: 'Warranty and return reminders, budget alerts and monthly bills', importance: Importance.defaultImportance),
  );

  @override
  Future<void> init() async {
    await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> requestPermission() async => await _android?.requestNotificationsPermission() ?? true;

  @override
  Future<void> showNow(int id, String title, String body) =>
      _plugin.show(id: id, title: title, body: body, notificationDetails: _details);

  @override
  Future<void> scheduleAt(int id, DateTime when, String title, String body) => _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
        notificationDetails: _details,
        // Inexact: no exact-alarm permission needed; a reminder a few minutes late is fine.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  @override
  Future<void> scheduleMonthly(int id, DateTime first, String title, String body) => _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(first.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        // Repeats on the same day of the month and time (in UTC: for Malaysia, 9:00 is 01:00 the same day).
        matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<List<int>> pendingIds() async => [for (final r in await _plugin.pendingNotificationRequests()) r.id];

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
