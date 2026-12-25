// Tests for the tax relief keyword matcher (UC06) using the built-in rules and a few small custom ones.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/relief.dart';
import 'package:keihi/services/relief_matcher.dart';

String? _key(String item, [List<Relief> reliefs = kReliefs]) => matchRelief(item, reliefs)?.key;

void main() {
  group('qualifying items', () {
    for (final (item, key) in const [
      ('ASUS VIVOBOOK 15 LAPTOP', 'Lifestyle'),
      ('Samsung Galaxy A55 Smartphone', 'Lifestyle'),
      ('APPLE IPHONE 16 128GB', 'Lifestyle'),
      ('Atomic Habits Book', 'Lifestyle'),
      ('The Star newspaper', 'Lifestyle'),
      ('Unifi home fibre 300Mbps', 'Lifestyle'),
      ('GYM MEMBERSHIP (MONTHLY)', 'Sports'),
      ('Yonex Badminton Racket', 'Sports'),
      ('Badminton court rental 2 hrs', 'Sports'),
      ('Influenza vaccine', 'Medical'),
      ('Scaling & polishing (dental)', 'Medical'),
      ('COVID-19 self test kit', 'Medical'),
      ('Omron blood pressure monitor', 'Medical'),
      ('Wheelchair foldable', 'Disability equipment'),
      ('TASKA monthly fee', 'Childcare'),
      ('Spectra breast pump', 'Breastfeeding'),
      ('Breastmilk bag 50pcs', 'Breastfeeding'),
      ('Samsung Galaxy Tab S9', 'Lifestyle'),
      ('Zoo Negara entrance ticket', 'Tourism'),
      ('Outdoor CCTV camera', 'EV & home'),
      ('Medical card premium', 'Insurance'),
    ]) {
      test('"$item" -> $key', () => expect(_key(item), key));
    }
  });

  group('excluded items', () {
    for (final item in const [
      'Football jersey',
      'Nike running sports shoes',
      'Badminton shoes',
      'GP consultation',
      'Panadol 500mg 10s',
      'iPhone 20W charger',
      'Samsung phone case',
      'A4 notebook 80 pages',
      'Whey protein 2kg',
      'Vitamin C 1000mg',
      'Motor takaful renewal',
      'Antibiotic 500mg tablet',
      'Yonex racket bag',
    ]) {
      test('"$item" is not tagged', () => expect(_key(item), isNull));
    }
  });

  group('case, punctuation and plurals', () {
    test('case does not matter', () {
      expect(_key('laptop'), 'Lifestyle');
      expect(_key('LAPTOP'), 'Lifestyle');
      expect(_key('LaPtOp'), 'Lifestyle');
    });

    test('punctuation and extra spaces are ignored', () {
      expect(_key('E-Book: "Deep Work"'), 'Lifestyle');
      expect(_key('  gym   membership!! '), 'Sports');
      expect(_key('Full-body check-up'), 'Medical');
    });

    test('simple plurals match', () {
      expect(_key('2 x badminton rackets'), 'Sports');
      expect(_key('Story books set'), 'Lifestyle');
    });
  });

  group('whole words only', () {
    test('"book" does not match inside other words', () {
      expect(_key('Bookmarked folder'), isNull);
      expect(_key('Facebook ads'), isNull);
    });

    test('"zoo" does not match "zoom", "gp" does not match "gps"', () {
      expect(_key('Zoom Pro subscription'), isNull);
      expect(_key('GPS tracker'), isNull);
    });

    test('an empty name is not tagged', () => expect(_key('  --  '), isNull));
    test('everyday items are not tagged', () {
      expect(_key('Milo 1kg'), isNull);
      expect(_key('Nasi lemak ayam'), isNull);
    });
  });

  group('ambiguous items', () {
    const reliefs = [
      Relief('A', 100, '', keywords: ['course']),
      Relief('B', 100, '', keywords: ['course']),
      Relief('C', 100, '', keywords: ['online course']),
    ];

    test('a tie between two reliefs gives null', () {
      expect(matchRelief('Weekend course', reliefs.sublist(0, 2)), isNull);
    });

    test('the longer, more specific keyword wins', () {
      expect(matchRelief('Online course: Excel', reliefs), const ReliefMatch('C', 'online course'));
    });

    test('several keywords from the same relief are not a tie', () {
      expect(_key('Laptop and tablet bundle'), 'Lifestyle');
    });
  });

  group('ai == false reliefs', () {
    test('are never tagged automatically', () {
      expect(_key('Parents medical bill'), isNull);
      expect(_key('Nursing home fee'), isNull);
    });

    test('even when they are the only match', () {
      const reliefs = [Relief('Only me', 100, '', ai: false, keywords: ['special'])];
      expect(matchRelief('Special item', reliefs), isNull);
    });
  });

  group('excludes', () {
    test('an exclude beats a keyword from another relief', () {
      const reliefs = [
        Relief('A', 100, '', keywords: ['racket']),
        Relief('B', 100, '', excludes: ['bag']),
      ];
      expect(matchRelief('Racket bag', reliefs), isNull);
    });

    test('isExcludedFrom checks one relief only', () {
      final sports = kReliefs.firstWhere((r) => r.key == 'Sports');
      expect(isExcludedFrom('Running shoes', sports), isTrue);
      expect(isExcludedFrom('Yoga mat', sports), isFalse);
    });
  });


  group('laptop accessories are not relief, the laptop still is', () {
    for (final item in const ['Laptop sleeve', 'Laptop bag', 'Backpack', 'LAPTOP SLEEVE 14IN', 'Laptop backpack 15.6"']) {
      test('"$item" is not relief', () => expect(_key(item), isNull));
    }
    test('"Laptop 14in 16GB 512GB" is still Lifestyle', () => expect(_key('Laptop 14in 16GB 512GB'), 'Lifestyle'));
  });

  test('the matched keyword is reported', () {
    expect(matchRelief('Yonex Badminton Racket', kReliefs), const ReliefMatch('Sports', 'racket'));
  });
}
