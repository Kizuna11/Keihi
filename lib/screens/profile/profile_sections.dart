// The parts of the Profile page (UC09): the header with the budget arc, and pieces Settings reuses (category chips, AI feedback list).
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../services/ai_feedback.dart';
import '../../services/repo.dart';
import '../../models/budget_status.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/budget_card.dart';
import '../../widgets/category_style.dart';
import '../../widgets/count_up.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mascot.dart';
import '../../widgets/profile_avatar.dart';

/// A large round avatar (photo, else the name's initial, else the mascot) inside a thin arc that shows how much
/// of this month's budget is used (the Ledger ring's numbers), then the name and "@handle · Keihi user". Tapping
/// the avatar or the name opens Edit details.
class ProfileHeader extends StatelessWidget {
  final Map<String, dynamic> profile;
  final String? email;
  final double spent, budget; // this month, the same numbers as the Ledger's ring
  final VoidCallback onEdit;
  const ProfileHeader(
      {super.key, required this.profile, this.email, required this.spent, required this.budget, required this.onEdit});

  static const avatarRadius = 48.0, ring = 112.0;

  String get name => ((profile['name'] ?? '') as String).trim();

  /// "@aina" from "aina@example.com"; '' without an email.
  static String handleOf(String? email) => email == null || email.isEmpty ? '' : '@${email.split('@').first}';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pct = BudgetRing.percent(spent, budget);
    final handle = handleOf(email);
    return Semantics(
      button: true,
      label: [
        'Edit details',
        if (name.isNotEmpty) name,
        if (budget > 0) "$pct% of this month's budget used",
      ].join('. '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onEdit,
        borderRadius: Radii.medium,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
          child: Column(children: [
            SizedBox.square(
              dimension: ring,
              child: Stack(fit: StackFit.expand, children: [
                if (budget > 0)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: (spent / budget).clamp(0, 1).toDouble()),
                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : CountUpMoney.duration,
                    curve: Motion.curve,
                    builder: (c, v, _) => CircularProgressIndicator(
                      value: v,
                      strokeWidth: 3,
                      strokeCap: StrokeCap.round,
                      backgroundColor: cs.outlineVariant.withValues(alpha: 0.6),
                      color: BudgetStatus.of(spent, budget).color(c, normal: cs.primary),
                    ),
                  ),
                Center(child: _Avatar(profile: profile, name: name)),
              ]),
            ),
            const SizedBox(height: Space.m),
            if (name.isNotEmpty)
              Text(name, textAlign: TextAlign.center, style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: Space.xs),
            Text(handle.isEmpty ? 'Keihi user' : '$handle · Keihi user',
                textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final Map<String, dynamic> profile;
  final String name;
  const _Avatar({required this.profile, required this.name});

  @override
  Widget build(BuildContext context) {
    if (photoOf(profile) != null || name.isNotEmpty) {
      return ProfileAvatar(profile, radius: ProfileHeader.avatarRadius);
    }
    // No photo and no name yet: the mascot instead of a "?".
    return CircleAvatar(
      radius: ProfileHeader.avatarRadius,
      backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
      child: const Mascot(size: 64, expression: MascotExpression.idle),
    );
  }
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

/// UC06 (AI feedback) per AI source: the model names and their thumbs. Debug builds only (Settings > Scan feedback).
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
