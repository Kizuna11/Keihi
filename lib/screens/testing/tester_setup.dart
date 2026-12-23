// The short test's one intro screen (it is the agreement, kept on the phone with the date) and the optional
// About you card shown at the very end.
import 'package:flutter/material.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mascot.dart';
import 'usability_test_page.dart';

/// Opens the short test: the intro the first time (until "Next person"), then straight to the tasks.
Future<void> openShortTest(BuildContext context) async {
  final agreed = await UserTesting.instance.consentDate() != null;
  if (!context.mounted) return;
  await openPage(context, agreed ? const UsabilityTestPage() : const TestIntroPage());
}

/// "5 small tasks, then a few questions..." and one Start button, which records the agreement.
class TestIntroPage extends StatelessWidget {
  const TestIntroPage({super.key});

  Future<void> _start(BuildContext context) async {
    await UserTesting.instance.startTest();
    if (!context.mounted) return;
    await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const UsabilityTestPage()));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(Space.l), children: [
              const Center(child: Mascot(size: 80, expression: MascotExpression.wink)),
              const SizedBox(height: Space.l),
              Semantics(header: true, child: Text(UtText.introTitle, style: tt.headlineSmall, textAlign: TextAlign.center)),
              const SizedBox(height: Space.m),
              for (final line in UtText.introLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s),
                  child: Text(line, style: tt.bodyLarge, textAlign: TextAlign.center),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.m),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () => _start(context),
              child: const Text(UtText.introStart),
            ),
          ),
        ]),
      ),
    );
  }
}

/// "Help us read the results (optional)": three rows of chips and a Skip button.
class AboutYouCard extends StatelessWidget {
  final AboutYou value;
  final ValueChanged<AboutYou> onChanged;
  final VoidCallback onSkip;
  const AboutYouCard({super.key, required this.value, required this.onChanged, required this.onSkip});

  Widget _row(BuildContext context, String label, List<(String, String)> options, String? current, AboutYou Function(String?) set) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: tt.titleSmall),
        const SizedBox(height: Space.xs),
        Wrap(spacing: Space.s, runSpacing: Space.s, children: [
          for (final (key, text) in options)
            ChoiceChip(
              label: Text(text),
              selected: current == key,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (on) => onChanged(set(on ? key : null)),
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.s),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(UtText.aboutTitle, style: Theme.of(context).textTheme.titleMedium)),
          const SizedBox(height: Space.m),
          _row(context, UtText.roleLabel, UtText.roles, v.role, (x) => (role: x, ageGroup: v.ageGroup, watched: v.watched)),
          _row(context, UtText.ageLabel, UtText.ages, v.ageGroup, (x) => (role: v.role, ageGroup: x, watched: v.watched)),
          _row(context, UtText.watchedLabel, UtText.watched, v.watched,
              (x) => (role: v.role, ageGroup: v.ageGroup, watched: x)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(64, 48)), onPressed: onSkip, child: const Text(UtText.skip)),
          ),
        ]),
      ),
    );
  }
}
