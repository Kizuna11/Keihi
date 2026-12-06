// The sections of the Profile page (UC09): photo header, details form, categories, learned stores,
// AI feedback counts, appearance and account actions.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../models/txn.dart';
import '../../services/ai_feedback.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/privacy_notice.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/section_card.dart';
import '../auth/change_password_page.dart';
import '../onboarding/intro_page.dart';
import 'learned_stores_page.dart';

/// Large avatar with a camera badge, and the account email under it.
class PhotoHeader extends StatelessWidget {
  final Map<String, dynamic> profile;
  final VoidCallback onTap;
  const PhotoHeader({super.key, required this.profile, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      Center(
        child: Semantics(
          button: true,
          label: 'Change profile photo',
          child: GestureDetector(
            onTap: onTap,
            child: Stack(children: [
              ProfileAvatar(profile, radius: 52),
              Positioned(
                right: 0,
                bottom: 0,
                child: CircleAvatar(
                    radius: 18,
                    backgroundColor: cs.primary,
                    child: Icon(Icons.camera_alt, size: 18, color: cs.onPrimary)),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: Space.s),
      Center(
          child: Text(FirebaseAuth.instance.currentUser?.email ?? '', style: TextStyle(color: cs.onSurfaceVariant))),
    ]);
  }
}

/// Name and monthly budget, saved with the Save button.
class DetailsSection extends StatelessWidget {
  final TextEditingController name, budget;
  final VoidCallback onSave;
  const DetailsSection({super.key, required this.name, required this.budget, required this.onSave});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Details',
      child: Column(children: [
        TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: Space.m),
        TextField(
            controller: budget,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Monthly budget',
                prefixText: 'RM ',
                helperText: 'Leave empty for no budget',
                prefixIcon: Icon(Icons.savings_outlined))),
        const SizedBox(height: Space.m),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: onSave, child: const Text('Save'))),
      ]),
    );
  }
}

/// Built-in categories (fixed) and the user's own (removable), with an Add chip.
class CategoriesSection extends StatelessWidget {
  final Map<String, dynamic> profile;
  const CategoriesSection({super.key, required this.profile});

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Categories',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Built-in categories stay. Remove your own anytime; saved transactions keep their category.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: Space.m),
          Wrap(spacing: Space.s, runSpacing: Space.s, children: [
            for (final k in Repo.categoriesOf(profile))
              kCategories.contains(k)
                  ? Chip(avatar: CategoryIcon(k), label: Text(k))
                  : InputChip(
                      avatar: CategoryIcon(k),
                      label: Text(k),
                      onDeleted: () => Repo.removeCategory(k),
                    ),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
              onPressed: () async {
                final c = await askCategory(context, Repo.categoriesOf(profile));
                if (c != null && !kCategories.contains(c)) Repo.addCategory(c);
              },
            ),
          ]),
        ]),
      );
}

/// UC06 (AI feedback): how many thumbs up and down each AI source got. Counts only, for the report.
class AiFeedbackSection extends StatelessWidget {
  const AiFeedbackSection({super.key});

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'AI feedback',
        child: StreamBuilder<List<Txn>>(
          stream: Repo.txns(),
          builder: (c, s) {
            final counts = countFeedback(s.data ?? const []);
            final muted = TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant);
            if (counts.isEmpty) {
              return Text('No feedback yet. Answer "Is this result correct?" when you review a scan.', style: muted);
            }
            return Column(children: [
              for (final e in counts.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(e.key),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.thumb_up_outlined, size: 16),
                    Text(' ${e.value.good}    '),
                    const Icon(Icons.thumb_down_outlined, size: 16),
                    Text(' ${e.value.bad}'),
                  ]),
                ),
            ]);
          },
        ),
      );
}

/// Link to the Learned stores page.
class LearnedSection extends StatelessWidget {
  const LearnedSection({super.key});

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'What Keihi has learned',
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history),
          title: const Text('Learned stores'),
          subtitle: const Text('Names, categories, total rows and tax relief choices from your saved receipts'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openPage(context, const LearnedStoresPage()),
        ),
      );
}

/// Light / dark / system mode and the theme colour.
class AppearanceSection extends StatelessWidget {
  final Map<String, dynamic> profile;
  const AppearanceSection({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final mode = themeModeOf(profile['themeMode']);
    final color = (profile['themeColor'] ?? kDefaultThemeColor) as String;
    return SectionCard(
      title: 'Appearance',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
              ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
            ],
            selected: {mode},
            onSelectionChanged: (v) => Repo.saveProfile({'themeMode': v.first.name}),
          ),
        ),
        const SizedBox(height: Space.m),
        Text('Colour', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: Space.s),
        Wrap(spacing: Space.s, runSpacing: Space.s, children: [
          for (final e in kThemeColors.entries)
            Tooltip(
              message: e.key,
              child: Semantics(
                selected: e.key == color,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Repo.saveProfile({'themeColor': e.key}),
                  // 48 dp touch target; the check is dark on light colours (yellow) and white on dark ones.
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: e.value,
                        child: e.key == color
                            ? Icon(Icons.check,
                                color: e.value.computeLuminance() > 0.4 ? KeihiColors.charcoal : Colors.white)
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// Privacy notice, change password, log out and delete account.
class AccountSection extends StatelessWidget {
  final VoidCallback onDeleteAccount;
  const AccountSection({super.key, required this.onDeleteAccount});

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Account',
        child: Column(children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.waving_hand_outlined),
            title: const Text('Show intro again'),
            subtitle: const Text('The three-page tour of Keihi'),
            onTap: () => showIntro(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy'),
            subtitle: const Text('What happens to your receipt photos and details'),
            onTap: () => showPrivacyNotice(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.password),
            title: const Text('Change password'),
            onTap: () => openPage(context, const ChangePasswordPage()),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout),
            title: const Text('Log out'),
            onTap: () => FirebaseAuth.instance.signOut(),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
            title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            onTap: onDeleteAccount,
          ),
        ]),
      );
}
