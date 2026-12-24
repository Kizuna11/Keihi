// Regression test: the first tap on a login field keeps the focus and the keyboard, after the entrance animation has ended.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/screens/auth/login_screen.dart';
import 'package:keihi/theme/keihi_theme.dart';
import 'package:keihi/widgets/motion.dart';

void main() {
  // The fields fade in (Stagger). They used to be rebuilt from scratch on the first setState after the fade
  // ended (the focus change of that first tap), which closed the keyboard connection, so the first tap's typing
  // was lost (found by the phone tests F01 to F03).
  testWidgets('the first tap on Email opens the keyboard and keeps it while typing', (t) async {
    await t.pumpWidget(MaterialApp(theme: keihiTheme(KeihiColors.yellow, Brightness.light), home: const LoginScreen()));
    await t.pump(StaggerScope.total + const Duration(seconds: 1)); // the entrance animations have ended
    await t.pump(const Duration(seconds: 1));
    final email = find.widgetWithText(TextField, 'Email');
    final editable = t.state(find.descendant(of: email, matching: find.byType(EditableText)));

    await t.tap(email);
    await t.pump();
    expect(t.state(find.descendant(of: email, matching: find.byType(EditableText))), same(editable),
        reason: 'the field must not be rebuilt by its own focus change');
    expect(t.widget<TextField>(email).focusNode!.hasFocus, isTrue);
    expect(t.testTextInput.hasAnyClients, isTrue, reason: 'the keyboard is connected');

    t.testTextInput.enterText('a@b.co'); // types into the connection the tap opened, without tapping again
    await t.pump();
    expect(t.widget<TextField>(email).controller!.text, 'a@b.co');
  });

  testWidgets('Stagger keeps its child\'s state across a rebuild after the animation', (t) async {
    var made = 0;
    Widget app(String label) => MaterialApp(
        home: StaggerScope(child: Column(children: [Stagger(index: 0, child: _Counted(label, onInit: () => made++))])));
    await t.pumpWidget(app('a'));
    expect(made, 1);
    await t.pump(StaggerScope.total + const Duration(milliseconds: 100)); // the animation has ended
    await t.pumpWidget(app('b')); // a rebuild, as a setState in the page would do
    expect(find.text('b'), findsOneWidget);
    expect(made, 1, reason: 'the child keeps its element and state');
  });
}

class _Counted extends StatefulWidget {
  final String label;
  final VoidCallback onInit;
  const _Counted(this.label, {required this.onInit});
  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => Text(widget.label);
}
