// User testing on this phone: consent, tester code, About you, task timers and answers, the daily limit, and sending.
import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';
import '../config/feature_flags.dart';
import '../models/user_testing.dart';
import 'device_store.dart';
import 'repo.dart';

/// How a send went. [queued]: Firestore keeps it and sends it when the phone is online.
enum SendOutcome { sent, queued, failed, limit, disabled }

/// The optional About you answers (keys from UtText.roles, ages and watched).
typedef AboutYou = ({String? role, String? ageGroup, String? watched});

class UserTesting {
  UserTesting({DeviceStore? store, Future<void> Function(Map<String, dynamic>)? send, DateTime Function()? now,
      Future<String> Function()? deviceModel, this.enabled = kUserTestingEnabled, this.queuedAfter = const Duration(seconds: 4)})
      : _storeOverride = store,
        _send = send ?? Repo.addUserTesting,
        _now = now ?? DateTime.now,
        _deviceModel = deviceModel ?? _askDeviceModel;

  /// The app's instance. Tests replace it.
  static UserTesting instance = UserTesting();

  final DeviceStore? _storeOverride;
  DeviceStore get _store => _storeOverride ?? DeviceStore.instance;
  final Future<void> Function(Map<String, dynamic>) _send;
  final DateTime Function() _now;
  final Future<String> Function() _deviceModel;
  final bool enabled;

  /// The reason the last send failed (shown next to "Couldn't send" so a failure can be diagnosed).
  String? lastError;

  /// A send that has not reached the server after this long is reported as queued (offline).
  final Duration queuedAfter;

  static const _consent = 'ut:consent', _code = 'ut:code', _about = 'ut:about', _aboutAsked = 'ut:aboutAsked';
  static const _starts = 'ut:taskStarts', _results = 'ut:taskResults', _submitted = 'ut:submitted';
  static const _day = 'ut:day', _dayCount = 'ut:dayCount', _scans = 'ut:scans', _prompted = 'ut:promptedAt';

  /// The phone's maker and model (for example "Samsung SM-A325F"), no unique ids. From MainActivity.
  static Future<String> _askDeviceModel() async {
    try {
      final m = await const MethodChannel('keihi/share').invokeMethod<String>('deviceModel');
      return (m == null || m.isEmpty) ? 'Android' : (m.length > 60 ? m.substring(0, 60) : m);
    } catch (_) {
      return 'Android';
    }
  }

  // Consent, code and About you.
  Future<DateTime?> consentDate() async => DateTime.tryParse(await _store.get<String>(_consent) ?? '');
  Future<void> giveConsent() => _store.set(_consent, _now().toIso8601String());
  Future<String?> code() => _store.get<String>(_code);
  Future<void> setCode(String code) => _store.set(_code, normaliseParticipantCode(code));
  Future<bool> aboutAsked() async => await _store.get<bool>(_aboutAsked) ?? false;
  Future<AboutYou> about() async {
    final m = await _store.get<Map<String, dynamic>>(_about) ?? const {};
    String? s(String k) => m[k] is String ? m[k] as String : null;
    return (role: s('role'), ageGroup: s('ageGroup'), watched: s('watched'));
  }

  Future<void> setAbout(AboutYou a) async {
    await _store.set(_about, {'role': ?a.role, 'ageGroup': ?a.ageGroup, 'watched': ?a.watched});
    await _store.set(_aboutAsked, true);
  }

  /// The tester's code, made up on this phone the first time (T and 7 random letters or digits): testers never type
  /// or see one, and it is not linked to the account.
  Future<String> ensureCode() async {
    final have = await code();
    if (have != null) return have;
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    final c = 'T${List.generate(7, (_) => chars[r.nextInt(chars.length)]).join()}';
    await _store.set(_code, c);
    return c;
  }

  /// "Start" on the short test's intro: the agreement (with the date) and a code.
  Future<void> startTest() async {
    await giveConsent();
    await ensureCode();
  }

  /// "Next person": the code, the agreement, About you and unsent task answers are cleared.
  Future<void> resetTester() async {
    for (final k in [_consent, _code, _about, _aboutAsked, _starts, _results]) {
      await _store.set(k, null);
    }
  }

  // Task timers: the start survives leaving the screen to do the task.
  Future<Map<String, dynamic>> _map(String k) async => Map<String, dynamic>.of(await _store.get<Map<String, dynamic>>(k) ?? {});
  Future<bool> isRunning(int task) async => (await _map(_starts)).containsKey('$task');
  Future<void> startTask(int task) async => _store.set(_starts, {...await _map(_starts), '$task': _now().millisecondsSinceEpoch});
  Future<void> cancelTask(int task) async => _store.set(_starts, (await _map(_starts))..remove('$task'));

  /// Milliseconds since [startTask], or null when the task was not started.
  Future<int?> elapsed(int task) async {
    final s = (await _map(_starts))['$task'];
    return s is int ? _now().millisecondsSinceEpoch - s : null;
  }

  Future<Map<int, TaskResult>> taskResults() async => {
        for (final r in [for (final v in (await _map(_results)).values) ?TaskResult.fromMap(v)]) r.task: r,
      };

  Future<void> saveTaskResult(TaskResult r) async {
    await _store.set(_results, {...await _map(_results), '${r.task}': r.toMap()});
    await cancelTask(r.task);
  }

  Future<void> clearTasks() async {
    await _store.set(_results, null);
    await _store.set(_starts, null);
  }

  Future<bool> hasSubmitted() async => await _store.get<bool>(_submitted) ?? false;

  String _today() => _now().toIso8601String().substring(0, 10);

  /// Sends one response of [type] (quick, usability or heuristic) with the tester's code, the group, About you, the
  /// app version and the phone model. Never the uid, name or email. [code] replaces the tester code (the expert
  /// review's evaluator code).
  Future<SendOutcome> submit(String type, Map<String, dynamic> answers, {String? code}) async {
    if (!enabled) return SendOutcome.disabled;
    final day = _today();
    final count = await _store.get<String>(_day) == day ? await _store.get<int>(_dayCount) ?? 0 : 0;
    if (count >= kMaxSubmissionsPerDay) return SendOutcome.limit;
    final a = await about();
    final doc = <String, dynamic>{
      'type': type,
      'participantCode': normaliseParticipantCode(code ?? '') ?? await ensureCode(),
      'appVersion': kAppVersion,
      'deviceModel': await _deviceModel(),
      'group': kTesterGroup,
      'role': ?a.role,
      'ageGroup': ?a.ageGroup,
      'watched': ?a.watched,
      ...answers,
    };
    await _store.set(_day, day);
    await _store.set(_dayCount, count + 1);
    await _store.set(_submitted, true);
    try {
      await _send(doc).timeout(queuedAfter);
      return SendOutcome.sent;
    } on TimeoutException {
      return SendOutcome.queued; // Firestore keeps the write and sends it when online
    } catch (e) {
      final s = e.toString().replaceAll('\n', ' ');
      lastError = s.length > 180 ? s.substring(0, 180) : s;
      return SendOutcome.failed;
    }
  }

  /// Called after each new scanned receipt is saved. True when the "How was scanning?" sheet should show: from the
  /// 3rd saved scan, for a tester who agreed and has a code, never after they have sent anything, at most once in
  /// 14 days.
  Future<bool> noteScanSaved() async {
    if (!enabled) return false;
    final n = (await _store.get<int>(_scans) ?? 0) + 1;
    await _store.set(_scans, n);
    if (n < 3 || await consentDate() == null || await code() == null || await hasSubmitted()) return false;
    final last = DateTime.tryParse(await _store.get<String>(_prompted) ?? '');
    if (last != null && _now().difference(last) < const Duration(days: 14)) return false;
    await _store.set(_prompted, _now().toIso8601String());
    return true;
  }
}
