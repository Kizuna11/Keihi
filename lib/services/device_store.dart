// Small settings kept on this phone only (never in Firestore), in a JSON file in the app's private folder.
import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Key-value store for device-only state: which budget alerts were already notified, and later the app lock and the
/// last exchange rate per currency. Reads and writes never throw; a broken file is treated as empty.
class DeviceStore {
  DeviceStore._(this._file);
  final Future<File> Function()? _file; // null: in memory only (tests)
  Map<String, dynamic>? _cache;

  static final instance =
      DeviceStore._(() async => File('${(await getApplicationSupportDirectory()).path}/device_settings.json'));

  /// A store on [file] (tests).
  factory DeviceStore.at(File file) => DeviceStore._(() async => file);

  /// A store that only lives in memory (widget tests, where real file I/O can't finish).
  factory DeviceStore.memory() => DeviceStore._(null).._cache = <String, dynamic>{};

  Future<Map<String, dynamic>> _read() async {
    if (_cache != null) return _cache!;
    try {
      final f = await _file!();
      final m = await f.exists() ? jsonDecode(await f.readAsString()) : null;
      _cache = m is Map<String, dynamic> ? m : <String, dynamic>{};
    } catch (_) {
      _cache = <String, dynamic>{};
    }
    return _cache!;
  }

  Future<T?> get<T>(String key) async {
    final v = (await _read())[key];
    return v is T ? v : null;
  }

  Future<void> set(String key, Object? value) async {
    final m = await _read();
    if (value == null) {
      m.remove(key);
    } else {
      m[key] = value;
    }
    if (_file == null) return;
    try {
      await (await _file()).writeAsString(jsonEncode(m), flush: true);
    } catch (_) {}
  }
}
