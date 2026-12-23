// Before any user-testing screen: the consent card, the tester code and the optional About you card (asked once).
import 'package:flutter/material.dart';
import '../../models/user_testing.dart';
import '../../models/user_testing_text.dart';
import '../../services/user_testing.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/large_title.dart';
import '../../widgets/settings_group.dart';

/// Shows whatever is still missing (consent, code, About you) and stores it on the phone. False when the tester
/// backed out.
Future<bool> ensureTester(BuildContext context) async {
  final ut = UserTesting.instance;
  final nav = Navigator.of(context);
  if (await ut.consentDate() == null) {
    final ok = await nav.push<bool>(MaterialPageRoute(builder: (_) => const ConsentPage()));
    if (ok != true) return false;
    await ut.giveConsent();
  }
  if (await ut.code() == null) {
    final code = await nav.push<String>(MaterialPageRoute(builder: (_) => const TesterCodePage()));
    if (code == null) return false;
    await ut.setCode(code);
  }
  if (!await ut.aboutAsked()) {
    final about = await nav.push<AboutYou>(MaterialPageRoute(builder: (_) => const AboutYouPage()));
    if (about == null) return false;
    await ut.setAbout(about);
  }
  return true;
}

const _consentIcons = [Icons.touch_app_outlined, Icons.block_outlined, Icons.school_outlined, Icons.front_hand_outlined];

/// The consent card, in the same style as the Privacy screen. Pops true on "I agree and continue".
class ConsentPage extends StatelessWidget {
  const ConsentPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LargeTitlePage(
      title: UtText.consentTitle,
      subtitle: UtText.consentSubtitle,
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () => Navigator.pop(context, true),
          child: const Text(UtText.consentAgree),
        ),
      ),
      children: [
        for (final (i, (label, text)) in UtText.consentGroups.indexed)
          SettingsGroup(label: label, children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.m),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: Radii.small),
                    child: SizedBox.square(
                        dimension: 40, child: Icon(_consentIcons[i], size: 22, color: cs.onSecondaryContainer)),
                  ),
                ),
                const SizedBox(width: Space.m),
                Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
              ]),
            ),
          ]),
      ],
    );
  }
}

/// Asks for the tester code (letters and digits, up to 8). Pops it in capitals.
class TesterCodePage extends StatefulWidget {
  const TesterCodePage({super.key});

  @override
  State<TesterCodePage> createState() => _TesterCodePageState();
}

class _TesterCodePageState extends State<TesterCodePage> {
  final _c = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go() {
    final code = normaliseParticipantCode(_c.text);
    if (code == null) return setState(() => _showError = true);
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: ListView(padding: const EdgeInsets.all(Space.l), children: [
          Semantics(header: true, child: Text(UtText.codeTitle, style: tt.headlineSmall)),
          const SizedBox(height: Space.s),
          Text(UtText.codeBody, style: tt.bodyLarge),
          const SizedBox(height: Space.l),
          TextField(
            controller: _c,
            autofocus: true,
            maxLength: 8,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _go(),
            onChanged: (_) {
              if (_showError) setState(() => _showError = false);
            },
            decoration: InputDecoration(labelText: UtText.codeLabel, errorText: _showError ? UtText.codeError : null),
          ),
          const SizedBox(height: Space.m),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: _go,
            child: const Text(UtText.codeContinue),
          ),
        ]),
      ),
    );
  }
}

/// The optional About you card: three rows of chips on one screen, and a big Skip. Pops the answers (all null
/// after Skip).
class AboutYouPage extends StatefulWidget {
  const AboutYouPage({super.key});

  @override
  State<AboutYouPage> createState() => _AboutYouPageState();
}

class _AboutYouPageState extends State<AboutYouPage> {
  String? _role, _age, _watched;

  Widget _row(String label, List<(String, String)> options, String? value, ValueChanged<String?> set) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(label, style: tt.titleMedium)),
        const SizedBox(height: Space.s),
        Wrap(spacing: Space.s, runSpacing: Space.s, children: [
          for (final (key, text) in options)
            ChoiceChip(
              label: Text(text),
              selected: value == key,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (on) => setState(() => set(on ? key : null)),
            ),
        ]),
      ]),
    );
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
              Semantics(header: true, child: Text(UtText.aboutTitle, style: tt.headlineSmall)),
              const SizedBox(height: Space.s),
              Text(UtText.aboutBody, style: tt.bodyLarge),
              const SizedBox(height: Space.l),
              _row(UtText.roleLabel, UtText.roles, _role, (v) => _role = v),
              _row(UtText.ageLabel, UtText.ages, _age, (v) => _age = v),
              _row(UtText.watchedLabel, UtText.watched, _watched, (v) => _watched = v),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.m),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: () => Navigator.pop<AboutYou>(context, (role: _role, ageGroup: _age, watched: _watched)),
                child: const Text(UtText.aboutDone),
              ),
              const SizedBox(height: Space.s),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: () => Navigator.pop<AboutYou>(context, (role: null, ageGroup: null, watched: null)),
                child: const Text(UtText.skip),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
