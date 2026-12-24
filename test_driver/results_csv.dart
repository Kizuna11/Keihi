// Reading and writing the integration test result files (integration_test/results/*.csv).
import 'dart:io';

/// The rows of an existing CSV file written by this driver (or scripts/run_tests.ps1), by column name.
List<Map<String, String>> readCsv(String path) {
  final f = File(path);
  if (!f.existsSync()) return const [];
  final rows = parseCsv(f.readAsStringSync().replaceFirst('\uFEFF', ''));
  if (rows.isEmpty) return const [];
  final head = rows.first;
  return [
    for (final r in rows.skip(1))
      if (r.length > 1 || (r.isNotEmpty && r.first.isNotEmpty))
        {for (var i = 0; i < head.length; i++) head[i]: i < r.length ? r[i] : ''},
  ];
}

/// CSV with quoted cells ("a ""b"", c").
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[], cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"' && i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add('$cell');
      cell = StringBuffer();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add('$cell');
      rows.add(row);
      row = <String>[];
      cell = StringBuffer();
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) rows.add([...row, '$cell']);
  return rows;
}

void writeCsv(String path, List<String> lines) => File(path).writeAsStringSync('${lines.join('\n')}\n');

/// A CSV cell: quoted when it holds a comma, quote or line break.
String csvCell(Object? v) {
  final s = '${v ?? ''}';
  return s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}
