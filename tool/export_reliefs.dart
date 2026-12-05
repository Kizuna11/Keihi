// Writes the built-in tax relief rules as the reliefs/{year} Firestore document: plain JSON to read and REST JSON to upload.
//
// Run from the project root:  dart run tool/export_reliefs.dart
// Then upload firestore/reliefs_<year>.rest.json as described in README "Tax relief rules".
import 'dart:convert';
import 'dart:io';
import 'package:keihi/models/relief.dart';

void main() {
  final doc = {...ReliefRules.defaults.toDoc(), 'source': 'LHDN YA ${ReliefRules.defaults.year}'};
  final year = doc['year'] as int;
  final now = DateTime.now().toUtc();
  const pretty = JsonEncoder.withIndent('  ');

  Directory('firestore').createSync();
  final plain = File('firestore/reliefs_$year.json')
    ..writeAsStringSync('${pretty.convert({...doc, 'updatedAt': now.toIso8601String()})}\n');
  final rest = File('firestore/reliefs_$year.rest.json')
    ..writeAsStringSync('${pretty.convert({
      'fields': {..._fields(doc), 'updatedAt': {'timestampValue': now.toIso8601String()}}
    })}\n');
  stdout.writeln('Wrote ${plain.path} and ${rest.path}');
}

/// Firestore REST API typed values.
Map<String, dynamic> _fields(Map<String, dynamic> m) => {for (final e in m.entries) e.key: _value(e.value)};

Map<String, dynamic> _value(Object? v) => switch (v) {
      bool b => {'booleanValue': b},
      int i => {'integerValue': '$i'},
      double d => {'doubleValue': d},
      String s => {'stringValue': s},
      List l => {'arrayValue': l.isEmpty ? <String, dynamic>{} : {'values': [for (final x in l) _value(x)]}},
      Map m => {'mapValue': {'fields': _fields(Map<String, dynamic>.from(m))}},
      _ => {'nullValue': null},
    };
