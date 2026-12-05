// Tests for the relief rules data (reliefs/{year} document parsing, built-in defaults, reliefOf).
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/services/relief_matcher.dart';

void main() {
  tearDown(() => ReliefRules.current = ReliefRules.defaults);

  test('every built-in relief has keywords; limits are unchanged', () {
    for (final r in kReliefs) {
      expect(r.keywords, isNotEmpty, reason: r.key);
    }
    expect({for (final r in kReliefs) r.key: r.limit}, {
      'Lifestyle': 2500, 'Sports': 1000, 'Medical': 10000, 'Parents medical': 8000, 'Disability equipment': 6000,
      'Education': 7000, 'Childcare': 3000, 'Breastfeeding': 1000, 'Tourism': 1000, 'EV & home': 2500,
      'Insurance': 4000,
    });
  });

  test('older code that creates a Relief without the new fields still works', () {
    const r = Relief('Test', 100, 'Something');
    expect(r.keywords, isEmpty);
    expect(r.excludes, isEmpty);
    expect(r.note, '');
    expect(r.ai, isTrue);
  });

  test('a valid document is read', () {
    final rules = ReliefRules.fromDoc(2026, {
      'year': 2026,
      'updatedAt': DateTime(2026, 11, 1),
      'source': 'LHDN YA 2026',
      'reliefs': [
        {'key': 'Lifestyle', 'limit': 2500, 'covers': 'Books', 'ai': true, 'keywords': ['book'], 'excludes': ['notebook'], 'note': ''},
      ],
    })!;
    expect(rules.year, 2026);
    expect(rules.updatedAt, DateTime(2026, 11, 1));
    expect(rules.source, 'LHDN YA 2026');
    expect(rules.builtIn, isFalse);
    expect(rules.reliefs.single.keywords, ['book']);
    expect(rules.reliefs.single.excludes, ['notebook']);
  });

  test('malformed entries are skipped, the rest are kept', () {
    final rules = ReliefRules.fromDoc(2026, {
      'reliefs': [
        {'key': '', 'limit': 100},
        {'key': 'NoLimit'},
        {'key': 'Negative', 'limit': -1},
        'not a map',
        {'key': 'Sports', 'limit': 1000, 'keywords': ['racket', 3, '']},
      ],
    })!;
    expect(rules.reliefs.map((r) => r.key), ['Sports']);
    expect(rules.reliefs.single.keywords, ['racket']);
    expect(rules.source, 'LHDN YA 2026');
  });

  test('a missing or unusable document gives null, so the built-in list stays', () {
    expect(ReliefRules.fromDoc(2026, null), isNull);
    expect(ReliefRules.fromDoc(2026, {'reliefs': 'oops'}), isNull);
    expect(ReliefRules.fromDoc(2026, {'reliefs': []}), isNull);
    expect(ReliefRules.fromDoc(2026, {'reliefs': [{'key': 'x'}]}), isNull);
  });

  test('the built-in list survives a round trip through the document format', () {
    final back = ReliefRules.fromDoc(kReliefYear, ReliefRules.defaults.toDoc())!;
    expect([for (final r in back.reliefs) r.toMap()], [for (final r in kReliefs) r.toMap()]);
  });

  test('reliefOf uses the loaded rules, and still knows built-in keys', () {
    ReliefRules.current = const ReliefRules(year: 2026, reliefs: [Relief('New relief', 500, 'x')]);
    expect(reliefOf('New relief')?.limit, 500);
    expect(reliefOf('Lifestyle'), isNotNull);
    expect(reliefOf('None'), isNull);
  });

  test('no built-in keyword is cancelled by an exclude or tied with another relief', () {
    final dead = [
      for (final r in kReliefs.where((r) => r.ai))
        for (final k in r.keywords)
          if (matchRelief(k, kReliefs)?.key != r.key) '${r.key}: "$k" -> ${matchRelief(k, kReliefs)?.key}'
    ];
    expect(dead, isEmpty);
  });
}
