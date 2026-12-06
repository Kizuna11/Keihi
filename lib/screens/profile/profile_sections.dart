// The sections of the Profile page (UC09): photo header with name, stats, quick tiles, details form, categories,
// learned stores, AI feedback counts, appearance and account actions.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../models/txn.dart';
import '../../services/ai_feedback.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/motion.dart';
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

/// Shortcuts to pages that also have a row further down.
class ProfileQuickTiles extends StatelessWidget {
  const ProfileQuickTiles({super.key});

  @override
  Widget build(BuildContext context) => QuickActions([
        QuickAction(Icons.history, 'Learned stores', () => openPage(context, const LearnedStoresPage())),
        QuickAction(Icons.savings_outlined, 'Tax relief', () => openPage(context, ReliefPage(year: DateTime.now().year))),
        QuickAction(Icons.privacy_tip_outlined, 'Privacy', () => showPrivacyNotice(context)),
        QuickAction(Icons.waving_hand_outlined, 'Intro', () => showIntro(context)),
      ]);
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
        child: SettingsRow(
          icon: Icons.history,
          title: 'Learned stores',
          subtitle: 'Names, categories, total rows and tax relief choices from your saved receipts',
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
        // System, Light and Dark, each with a small live preview in the current colour. System follows the
        // phone's own light or dark setting.
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, m) in const [ThemeMode.system, ThemeMode.light, ThemeMode.dark].indexed) ...[
            if (i > 0) const SizedBox(width: Space.s),
            Expanded(
              child: ThemeModeCard(
                mode: m,
                accent: kThemeColors[color] ?? KeihiColors.yellow,
                selected: m == mode,
                onTap: () => Repo.saveProfile({'themeMode': m.name}),
              ),
            ),
          ],
        ]),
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

/// One choice of light, dark or system mode: a preview drawn with that mode's colours, its name and a check
/// when it is selected.
class ThemeModeCard extends StatelessWidget {
  final ThemeMode mode;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;
  const ThemeModeCard({super.key, required this.mode, required this.accent, required this.selected, required this.onTap});

  static String labelOf(ThemeMode m) => switch (m) {
        ThemeMode.system => 'System',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final label = labelOf(mode);
    return Semantics(
      button: true,
      selected: selected,
      label: mode == ThemeMode.system ? '$label, use device settings' : label,
      excludeSemantics: true,
      child: PressScale(
        child: InkWell(
          onTap: onTap,
          borderRadius: Radii.small,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.short,
            padding: const EdgeInsets.all(Space.s),
            decoration: BoxDecoration(
              borderRadius: Radii.small,
              border: Border.all(color: selected ? cs.primary : cs.outlineVariant, width: selected ? 2 : 1),
            ),
            child: Column(children: [
              AspectRatio(
                aspectRatio: 0.8,
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                  child: mode == ThemeMode.system
                      // Half light, half dark: the same picture, with the dark one over its right half.
                      ? Stack(fit: StackFit.expand, children: [
                          _Preview(accent, Brightness.light),
                          ClipRect(clipper: const _RightHalf(), child: _Preview(accent, Brightness.dark)),
                        ])
                      : _Preview(accent, mode == ThemeMode.dark ? Brightness.dark : Brightness.light),
                ),
              ),
              const SizedBox(height: Space.s),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (selected) ...[Icon(Icons.check_circle, size: 18, color: cs.primary), const SizedBox(width: Space.xs)],
                Flexible(
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A tiny Ledger in one mode's colours: the header band, a total, two rows and the Scan button.
class _Preview extends StatelessWidget {
  final Color accent;
  final Brightness brightness;
  const _Preview(this.accent, this.brightness);

  @override
  Widget build(BuildContext context) {
    final theme = keihiTheme(accent, brightness);
    final cs = theme.colorScheme;
    final brand = theme.extension<BrandColors>()!;
    Widget line(double w, Color c) => FractionallySizedBox(
        widthFactor: w,
        alignment: Alignment.centerLeft,
        child: Container(height: 5, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))));
    return ColoredBox(
      color: cs.surface,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 26,
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          decoration: BoxDecoration(gradient: LinearGradient(colors: brand.hero)),
          child: Align(alignment: Alignment.topLeft, child: line(0.5, brand.heroNumber)),
        ),
        Padding(
          padding: const EdgeInsets.all(6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            line(0.8, cs.onSurface.withValues(alpha: 0.35)),
            const SizedBox(height: 5),
            line(0.6, cs.onSurface.withValues(alpha: 0.2)),
          ]),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Center(
            child: Container(
                width: 16, height: 16, decoration: BoxDecoration(color: brand.fill, shape: BoxShape.circle)),
          ),
        ),
      ]),
    );
  }
}

/// Keeps the right half of its child (the dark side of the System preview).
class _RightHalf extends CustomClipper<Rect> {
  const _RightHalf();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(size.width / 2, 0, size.width, size.height);
  @override
  bool shouldReclip(_RightHalf old) => false;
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
