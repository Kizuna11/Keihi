// Profile has no stray hairlines: the Streak and badges card and the stats row are spaced with padding, and the
// card still shows the streak, the best so far and the badge count.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/badges.dart';
import 'package:keihi/services/device_store.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/profile_stats.dart';
import 'package:keihi/widgets/streak_badges_card.dart';

Widget _app(Widget child, {double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

void main() {
  final badges = [
    for (final (i, id) in BadgeId.values.indexed)
      KeihiBadge(id, 'Badge $i', 'Do thing $i', Icons.star_outline, i < 4),
  ];

  testWidgets('Streak and badges: the text and badges, and no line under "Best so far" or above the count', (t) async {
    await t.pumpWidget(_app(StreakBadgesCard(
        streak: 3, best: 5, badges: badges, ready: false, seenKey: 'k', store: DeviceStore.memory())));
    expect(find.text('3-day streak'), findsOneWidget);
    expect(find.text('Best so far: 5 days'), findsOneWidget);
    expect(find.text('4 of ${badges.length} badges'), findsOneWidget);
    expect(find.byType(BadgeTile), findsNWidgets(badges.length));
    expect(find.descendant(of: find.byType(StreakBadgesCard), matching: find.byType(Divider)), findsNothing);
    final best = t.getRect(find.text('Best so far: 5 days'));
    final count = t.getRect(find.text('4 of ${badges.length} badges'));
    expect(count.top - best.bottom, greaterThanOrEqualTo(Space.m), reason: 'padding keeps them apart');
  });

  testWidgets('the stats row: three values, no hairlines between them', (t) async {
    await t.pumpWidget(_app(const ProfileStatsRow(
        ProfileStats(receiptsThisMonth: 29, reliefItemsThisYear: 3, totalThisMonth: 390.96))));
    expect(find.text('29'), findsOneWidget);
    expect(find.byType(VerticalDivider), findsNothing);
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('largest text on a small phone: no overflow', (t) async {
    await t.pumpWidget(_app(
        Column(children: [
          const ProfileStatsRow(ProfileStats(receiptsThisMonth: 29, reliefItemsThisYear: 3, totalThisMonth: 390.96)),
          StreakBadgesCard(streak: 0, best: 0, badges: badges, ready: false, seenKey: 'k', store: DeviceStore.memory()),
        ]),
        scale: 2));
    expect(t.takeException(), isNull);
  });
}
