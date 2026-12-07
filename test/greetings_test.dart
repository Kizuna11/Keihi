// Greetings: the time boundaries, the name fallback, the subline priority, the streak, the mood and the once-per-open entrance.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/greetings.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/home_greeting.dart';
import 'package:keihi/widgets/mascot.dart';

Txn _t(DateTime d, [double a = 10]) => Txn(store: 'S', amount: a, date: d, category: 'Food');
DateTime _at(int h, int m) => DateTime(2026, 12, 8, h, m);

void main() {
  test('boundaries: 04:59 night, 05:00 morning, 11:59/12:00, 17:59/18:00, 21:59/22:00', () {
    expect(greetingFor(_at(4, 59), 'Aina'), 'Still up, Aina?');
    expect(greetingFor(_at(5, 0), 'Aina'), 'Good morning, Aina');
    expect(greetingFor(_at(11, 59), 'Aina'), 'Good morning, Aina');
    expect(greetingFor(_at(12, 0), 'Aina'), 'Good afternoon, Aina');
    expect(greetingFor(_at(17, 59), 'Aina'), 'Good afternoon, Aina');
    expect(greetingFor(_at(18, 0), 'Aina'), 'Good evening, Aina');
    expect(greetingFor(_at(21, 59), 'Aina'), 'Good evening, Aina');
    expect(greetingFor(_at(22, 0), 'Aina'), 'Still up, Aina?');
    expect(greetingFor(_at(0, 0), 'Aina'), 'Still up, Aina?');
  });

  test('first name, falling back to "there"', () {
    expect(greetingFor(_at(9, 0), 'Aina Binti Ahmad'), 'Good morning, Aina');
    expect(greetingFor(_at(9, 0), ''), 'Good morning, there');
    expect(greetingFor(_at(9, 0), null), 'Good morning, there');
    expect(greetingFor(_at(23, 0), '  '), 'Still up, there?');
  });

  group('subline priority', () {
    final now = _at(15, 0);
    test('over budget beats everything', () {
      final s = sublineFor(all: [_t(now, 600)], budget: 500, now: now);
      expect(s.kind, SublineKind.overBudget);
      expect(s.text, "RM 100.00 over this month's budget");
    });
    test('then close to budget (80% or more)', () {
      expect(sublineFor(all: [_t(now, 400)], budget: 500, now: now).kind, SublineKind.closeToBudget);
      expect(sublineFor(all: [_t(now, 400)], budget: 500, now: now).text, "80% of this month's budget used");
      expect(sublineFor(all: [_t(now, 399)], budget: 500, now: now).kind, SublineKind.receiptsToday);
    });
    test('then receipts today', () {
      expect(sublineFor(all: [_t(now)], budget: 0, now: now).text, '1 receipt today');
      expect(sublineFor(all: [_t(now), _t(now)], budget: 0, now: now).text, '2 receipts today');
    });
    test('then an active streak', () {
      final all = [for (var i = 1; i <= 5; i++) _t(DateTime(2026, 12, 8 - i))];
      final s = sublineFor(all: all, budget: 0, now: now);
      expect(s.kind, SublineKind.streak);
      expect(s.text, '5 day streak. Keep it going!');
    });
    test('then "No receipts today yet. Tap Scan", and a neutral line at night', () {
      expect(sublineFor(all: [_t(DateTime(2026, 12, 1))], budget: 0, now: now).text, 'No receipts today yet. Tap Scan');
      expect(sublineFor(all: const [], budget: 0, now: _at(23, 0)).kind, SublineKind.neutral);
    });
    test('no budget set: never a budget line', () {
      expect(sublineFor(all: [_t(now, 9999)], budget: 0, now: now).kind, SublineKind.receiptsToday);
    });
  });

  test('streak: ends today, or yesterday when nothing is saved yet today; a gap breaks it', () {
    final now = _at(10, 0);
    expect(receiptStreak([_t(now), _t(DateTime(2026, 12, 7)), _t(DateTime(2026, 12, 6))], now), 3);
    expect(receiptStreak([_t(DateTime(2026, 12, 7)), _t(DateTime(2026, 12, 6))], now), 2);
    expect(receiptStreak([_t(DateTime(2026, 12, 6)), _t(DateTime(2026, 12, 5))], now), 0);
    expect(receiptStreak([_t(DateTime(2026, 12, 1)), _t(DateTime(2026, 11, 30))], DateTime(2026, 12, 2)), 2,
        reason: 'across a month');
  });

  test('mood: worried over budget, sleepy at night, happy with receipts or a streak, else calm', () {
    expect(greetingMood(SublineKind.overBudget, _at(23, 0)), GreetingMood.worried);
    expect(greetingMood(SublineKind.receiptsToday, _at(23, 0)), GreetingMood.sleepy);
    expect(greetingMood(SublineKind.receiptsToday, _at(9, 0)), GreetingMood.happy);
    expect(greetingMood(SublineKind.streak, _at(9, 0)), GreetingMood.happy);
    expect(greetingMood(SublineKind.nothingToday, _at(9, 0)), GreetingMood.calm);
  });

  Widget app(DateTime now, {bool reduce = false}) => MaterialApp(
        theme: keihiTheme(KeihiColors.yellow, Brightness.light),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(
            body: HomeGreeting(
                profile: const {'name': 'Aina Ahmad'},
                all: [_t(now)],
                budget: 0,
                foreground: KeihiColors.ink,
                mutedForeground: KeihiColors.ink,
                now: () => now),
          ),
        ),
      );

  testWidgets('reads the greeting and subline together; the mascot matches', (t) async {
    HomeGreeting.played = false;
    final handle = t.ensureSemantics();
    await t.pumpWidget(app(_at(9, 0), reduce: true));
    expect(find.bySemanticsLabel('Good morning, Aina. 1 receipt today'), findsOneWidget);
    expect(t.widget<Mascot>(find.byType(Mascot)).expression, MascotExpression.happy);
    await t.pumpWidget(app(_at(23, 30), reduce: true));
    expect(find.text('Still up, Aina?'), findsOneWidget);
    expect(t.widget<Mascot>(find.byType(Mascot)).expression, MascotExpression.sleepy);
    handle.dispose();
  });

  testWidgets('animates in once per app open, not on later builds', (t) async {
    HomeGreeting.played = false;
    await t.pumpWidget(app(_at(9, 0)));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpAndSettle();
    expect(HomeGreeting.played, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(_at(9, 0)));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse, reason: 'a second Ledger build shows it at once');
  });
}
