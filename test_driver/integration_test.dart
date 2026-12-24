// Host side of the integration tests: waits for the run on the phone and writes integration_test/results/*.csv, pass or fail.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';
import 'package:integration_test/common.dart';

Future<void> main() async {
  final driver = await FlutterDriver.connect();
  final json = await driver.requestData(null, timeout: const Duration(minutes: 45));
  await driver.close();
  final response = Response.fromJson(json);
  final data = response.data ?? const <String, dynamic>{};
  final dir = Directory('integration_test/results')..createSync(recursive: true);

  final functional = [for (final r in (data['functional'] as List? ?? const [])) Map<String, dynamic>.from(r as Map)];
  functional.sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
  _write('${dir.path}/functional.csv', [
    'id,name,result,notes',
    for (final r in functional) [r['id'], r['name'], r['result'], r['notes']].map(_csv).join(','),
  ]);

  final performance = [for (final r in (data['performance'] as List? ?? const [])) Map<String, dynamic>.from(r as Map)];
  String s(Object? v) => v is num ? v.toStringAsFixed(2) : '';
  _write('${dir.path}/performance.csv', [
    'action,run1,run2,run3,average,notes',
    for (final r in performance)
      [
        r['action'],
        for (var i = 0; i < 3; i++) s((r['runs'] as List).length > i ? (r['runs'] as List)[i] : null),
        s(r['average']),
        r['notes'],
      ].map(_csv).join(','),
  ]);

  File('${dir.path}/run.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
    'meta': data['meta'],
    'allTestsPassed': response.allTestsPassed,
    'failures': [for (final f in response.failureDetails ?? const <Failure>[]) {'test': f.methodName, 'details': f.details}],
  }));
  stdout.writeln('Wrote ${dir.path}/functional.csv (${functional.length} rows) and performance.csv (${performance.length} rows)');
  if (!response.allTestsPassed) stdout.writeln('Failure details:\n${response.formattedFailureDetails}');
  exit(response.allTestsPassed ? 0 : 1);
}

void _write(String path, List<String> lines) => File(path).writeAsStringSync('${lines.join('\n')}\n');

/// A CSV cell: quoted when it holds a comma, quote or line break.
String _csv(Object? v) {
  final s = '${v ?? ''}';
  return s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}
