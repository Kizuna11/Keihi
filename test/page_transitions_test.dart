// Tests for the page transitions: a page being pushed sits on an opaque background (the old page doesn't show
// through), Android's animation and timing are kept, and going back shows the page underneath again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/theme/opaque_page_transitions.dart';

void main() {
  final theme = keihiTheme(KeihiColors.yellow, Brightness.light);

  /// The backdrop colour behind the page showing [text]: the outermost colour box above it (the transition's
  /// own boxes sit inside it).
  Color backdropOf(WidgetTester t, String text) =>
      t.widgetList<ColoredBox>(find.ancestor(of: find.text(text), matching: find.byType(ColoredBox))).last.color;

  testWidgets('Android keeps its own transition and timing, wrapped', (t) async {
    final builder = theme.pageTransitionsTheme.builders[TargetPlatform.android];
    expect(builder, isA<OpaquePageTransitionsBuilder>());
    final inner = (builder! as OpaquePageTransitionsBuilder).inner;
    expect(inner, isA<PredictiveBackPageTransitionsBuilder>());
    expect(builder.transitionDuration, inner.transitionDuration);
    expect(builder.delegatedTransition, inner.delegatedTransition);
  });

  testWidgets('pushing: opaque behind the new page while it fades in; going back: clear again', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: theme,
      home: Builder(
        builder: (c) => Scaffold(
          body: Column(children: [
            const _Counter(),
            TextButton(
                onPressed: () => Navigator.push(
                    c, MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Transactions')))),
                child: const Text('Open')),
          ]),
        ),
      ),
    ));
    await t.tap(find.text('Count 0'));
    await t.pump();
    await t.tap(find.text('Open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100)); // mid-transition: the page is still fading in
    expect(backdropOf(t, 'Transactions'), theme.scaffoldBackgroundColor);
    await t.pumpAndSettle();

    Navigator.of(t.element(find.text('Transactions'))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(backdropOf(t, 'Transactions'), Colors.transparent);
    await t.pumpAndSettle();
    expect(find.text('Count 1'), findsOneWidget, reason: 'the page underneath keeps its state');
  });
}

class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _n = 0;
  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: () => setState(() => _n++), child: Text('Count $_n'));
}
