// The sections of the Profile page (UC09): photo header with name, stats, quick tiles, details form, categories,
// AI feedback counts, appearance and account actions. Each place has one way in from Profile.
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
import '../../widgets/profile_stats.dart';
import '../../widgets/quick_actions.dart';
import '../../widgets/section_card.dart';
import '../../widgets/settings_row.dart';
import '../auth/change_password_page.dart';
import '../ledger/relief_page.dart';
import '../onboarding/intro_page.dart';
import 'learned_stores_page.dart';

/// Large avatar with a camera badge, and the name and account email under it.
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
          label: 'Edit details',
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
      if (_name.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: Text(_name, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        ),
      Center(
          child: Text(FirebaseAuth.instance.currentUser?.email ?? '', style: TextStyle(color: cs.onSurfaceVariant))),
    ]);
  }

  String get _name => ((profile['name'] ?? FirebaseAuth.instance.currentUser?.displayName ?? '') as String).trim();
}

/// The stats row, from the saved transactions (the same stream as the Ledger).
class StatsSection extends StatelessWidget {
  const StatsSection({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Txn>>(
        stream: Repo.txns(),
        builder: (c, s) => ProfileStatsRow(ProfileStats.of(s.data ?? const [], DateTime.now())),
      );
}

/// The two pages Profile links to: Learned stores and Tax relief. (Privacy and the intro are rows under Account,
/// so each has one way in.)
class ProfileQuickTiles extends StatelessWidget {
  const ProfileQuickTiles({super.key});

  static const labels = ['Learned stores', 'Tax relief'];

  @override
  Widget build(BuildContext context) => QuickActions([
        QuickAction(Icons.history, labels[0], () => openPage(context, const LearnedStoresPage())),
        QuickAction(
            Icons.savings_outlined, labels[1], () => openPage(context, ReliefPage(year: DateTime.now().year))),
      ]);
}

/// Built-in categories (fixed) and the user's own (removable), with an Add chip.
class CategoriesSection extends StatelessWidget {
  final Map<String, dynamic> profile;
  const CategoriesSection({super.key, required this.profile});

  @override
  Widget build(BuildContext context) => SectionCard(title: 'Categories', child: CategoryChips(profile: profile));
}

/// The categories explanation and chips (in the Categories sheet from Settings).
class CategoryChips extends StatelessWidget {
  final Map<String, dynamic> profile;
  const CategoryChips({super.key, required this.profile});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
      ]);
}

/// UC06 (AI feedback) per AI source: the model names and their thumbs. Debug builds only.
class AiFeedbackList extends StatelessWidget {
  final Map<String, FeedbackCount> counts;
  const AiFeedbackList(this.counts, {super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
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
}

/// UC06 (AI feedback): how many thumbs up and down each AI source got. Counts only, for the report; Profile shows it
/// in debug builds only.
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

/// Privacy notice, change password, log out and delete account.
class AccountSection extends StatelessWidget {
  final VoidCallback onDeleteAccount;
  const AccountSection({super.key, required this.onDeleteAccount});

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Account',
        child: Column(children: [
          SettingsRow(
            icon: Icons.waving_hand_outlined,
            title: 'Show intro again',
            subtitle: 'The three-page tour of Keihi',
            onTap: () => showIntro(context),
          ),
          SettingsRow(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy',
            subtitle: 'What happens to your receipt photos and details',
            onTap: () => showPrivacyNotice(context),
          ),
          SettingsRow(
            icon: Icons.password,
            title: 'Change password',
            subtitle: 'The password you log in with',
            onTap: () => openPage(context, const ChangePasswordPage()),
          ),
          SettingsRow(
            icon: Icons.logout,
            title: 'Log out',
            subtitle: FirebaseAuth.instance.currentUser?.email,
            onTap: () => FirebaseAuth.instance.signOut(),
          ),
          SettingsRow(
            icon: Icons.delete_forever,
            title: 'Delete account',
            subtitle: 'Your account and all saved transactions',
            destructive: true,
            onTap: onDeleteAccount,
          ),
        ]),
      );
}
