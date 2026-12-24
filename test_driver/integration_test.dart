// Host side of the integration tests: waits for the run on the phone and writes integration_test/results/*.csv, pass or fail.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';
import 'package:integration_test/common.dart';
import 'results_csv.dart';

Future<void> main() async {
  final driver = await FlutterDriver.connect();
  final json = await driver.requestData(null, timeout: const Duration(minutes: 45));
  await driver.close();
  final response = Response.fromJson(json);
  final data = response.data ?? const <String, dynamic>{};
  final dir = Directory('integration_test/results')..createSync(recursive: true);

  // A run of some cases only (-Cases) replaces their rows and keeps the others; a full run starts from empty files
  // (scripts/run_tests.ps1 deletes them first).
  final functional = {
    for (final r in readCsv('${dir.path}/functional.csv')) r['id']!: <String, Object?>{...r},
    for (final r in (data['functional'] as List? ?? const [])) '${(r as Map)['id']}': Map<String, Object?>.from(r),
  }.values.toList()
    ..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
  writeCsv('${dir.path}/functional.csv', [
    'id,name,result,notes',
    for (final r in functional) [r['id'], r['name'], r['result'], r['notes']].map(csvCell).join(','),
  ]);

  // Each run cell is one clean run in seconds (empty = no clean run); the average only with three clean runs.
  String s(Object? v) => v is num ? v.toStringAsFixed(2) : '${v ?? ''}';
  final performance = <String, List<Object?>>{
    for (final r in readCsv('${dir.path}/performance.csv'))
      // An "app start (cold)" row without "process start" in its notes is the old in-process timing, which was
      // not a cold start: dropped (now "app start (warm, in-process)"; the real cold start comes from -ColdStart).
      if (r['action'] != 'app start (cold)' || (r['notes'] ?? '').contains('process start'))
        r['action']!: [r['action'], r['run1'], r['run2'], r['run3'], r['average'], r['notes']],
  };
  for (final raw in (data['performance'] as List? ?? const [])) {
    final r = Map<String, dynamic>.from(raw as Map);
    final runs = r['runs'] as List;
    performance['${r['action']}'] = [
      r['action'],
      for (var i = 0; i < 3; i++) runs.length > i ? runs[i] : null,
      r['average'],
      r['notes'],
    ];
  }
  writeCsv('${dir.path}/performance.csv', [
    'action,run1,run2,run3,average,notes',
    for (final row in performance.values) row.map(s).map(csvCell).join(','),
  ]);

  File('${dir.path}/run.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
    'meta': data['meta'],
    // The rows this run wrote (the CSV files also keep rows from earlier runs of other cases).
    'functionalThisRun': [for (final r in (data['functional'] as List? ?? const [])) '${(r as Map)['id']}'],
    'performanceThisRun': [for (final r in (data['performance'] as List? ?? const [])) '${(r as Map)['action']}'],
    'allTestsPassed': response.allTestsPassed,
    'failures': [for (final f in response.failureDetails ?? const <Failure>[]) {'test': f.methodName, 'details': f.details}],
  }));
  stdout.writeln('Wrote ${dir.path}/functional.csv (${functional.length} rows) and performance.csv (${performance.length} rows)');
  if (!response.allTestsPassed) stdout.writeln('Failure details:\n${response.formattedFailureDetails}');
  exit(response.allTestsPassed ? 0 : 1);
}

