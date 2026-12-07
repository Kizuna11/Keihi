// Empty and loading states: the shimmer moves (and is still with reduce animations), skeletons read "Loading", and every EmptyState builds with its action.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/empty_state.dart';
import 'package:keihi/widgets/skeleton.dart';

Widget _app(Widget child, {bool reduce = false, Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
      theme: keihiTheme(KeihiColors.yellow, b),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), disableAnimations: reduce, textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('the shimmer sweeps while loading', (t) async {
    await t.pumpWidget(_app(const ListSkeleton(card: true)));
    expect(find.byType(ShaderMask), findsOneWidget);
    await t.pump(const Duration(milliseconds: 300));
    expect(t.hasRunningAnimations, isTrue);
  });

  testWidgets('reduce animations: no shimmer and nothing running', (t) async {
    await t.pumpWidget(_app(const Column(children: [TilesSkeleton(), LinesSkeleton()]), reduce: true));
    await t.pumpAndSettle();
    expect(find.byType(ShaderMask), findsNothing);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('skeletons are read as "Loading"', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_app(const ListSkeleton(), reduce: true));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    handle.dispose();
  });

  for (final b in Brightness.values) {
    testWidgets('every empty state builds, ${b.name}, largest text', (t) async {
      for (final k in EmptyKind.values) {
        await t.pumpWidget(_app(SingleChildScrollView(child: EmptyState(k, actionLabel: 'Do it', onAction: () {})),
            b: b, scale: 2, reduce: true));
        expect(t.takeException(), isNull);
        expect(find.text(k.line), findsOneWidget);
      }
    });
  }

  testWidgets('one action button, which runs its action; none without an action', (t) async {
    var tapped = 0;
    await t.pumpWidget(_app(EmptyState(EmptyKind.noResults, actionLabel: 'Clear filters', onAction: () => tapped++),
        reduce: true));
    expect(find.byType(FilledButton), findsOneWidget);
    await t.tap(find.text('Clear filters'));
    expect(tapped, 1);
    await t.pumpWidget(_app(const EmptyState(EmptyKind.noLearnedStores), reduce: true));
    expect(find.byType(FilledButton), findsNothing);
    final size = t.getSize(find.byType(EmptyState));
    expect(size.height, greaterThan(0));
  });

  testWidgets('a custom message replaces the line', (t) async {
    await t.pumpWidget(_app(const EmptyState(EmptyKind.noReceipts, message: 'No transactions in May 2026.'), reduce: true));
    expect(find.text('No transactions in May 2026.'), findsOneWidget);
    expect(find.text(EmptyKind.noReceipts.line), findsNothing);
  });
}
