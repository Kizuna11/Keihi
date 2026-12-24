// Tests for the integration test result files: CSV cells that hold commas, quotes and line breaks survive a round trip.
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../test_driver/results_csv.dart';

void main() {
  test('a cell with a comma, quotes or a line break is quoted, and reads back the same', () {
    const cells = ['F07', 'Edit fields and save', 'FAIL', 'Timed out waiting for "Total", at app_test.dart:146\nnext'];
    final line = cells.map(csvCell).join(',');
    expect(line, startsWith('F07,Edit fields and save,FAIL,"'));
    expect(parseCsv('id,name,result,notes\n$line\n'), [
      ['id', 'name', 'result', 'notes'],
      cells,
    ]);
  });

  test('plain cells are left as they are; empty cells stay empty', () {
    expect(csvCell('4.63'), '4.63');
    expect(csvCell(null), '');
    expect(parseCsv('action,run1,run2\nsave a receipt,,1.20\r\n'), [
      ['action', 'run1', 'run2'],
      ['save a receipt', '', '1.20'],
    ]);
  });

  test('readCsv gives rows by column name, also from a file PowerShell wrote with a BOM', () {
    final dir = Directory.systemTemp.createTempSync('keihi_csv');
    final path = '${dir.path}/performance.csv';
    writeCsv(path, ['action,run1,notes', 'open the ledger,0.87,"try 2 failed: Bad state, No element"']);
    expect(readCsv(path), [
      {'action': 'open the ledger', 'run1': '0.87', 'notes': 'try 2 failed: Bad state, No element'},
    ]);
    File(path).writeAsStringSync('﻿"action","run1"\r\n"app start (cold)","0.91"\r\n');
    expect(readCsv(path), [
      {'action': 'app start (cold)', 'run1': '0.91'},
    ]);
    expect(readCsv('${dir.path}/missing.csv'), isEmpty);
    dir.deleteSync(recursive: true);
  });
}
