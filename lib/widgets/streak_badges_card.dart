// Profile's "Streak and badges" card: the current streak with a flame, a row of badges (locked ones greyed, with a hint), and a one-time "just unlocked" moment per badge remembered on this phone only.
import 'package:flutter/material.dart';
import '../models/badges.dart';
import '../services/device_store.dart';
import '../theme/keihi_theme.dart';
import 'dialogs.dart';
import 'mascot.dart';
import 'settings_group.dart';

class StreakBadgesCard extends StatefulWidget {
  final int streak, best;
  final List<KeihiBadge> badges;

  /// False while the receipts or learned stores are still loading: nothing is celebrated from half the data.
  final bool ready;

  /// The DeviceStore key holding the ids already celebrated (per account), e.g. `badgesSeen:<uid>`.
  final String seenKey;
  final DeviceStore? store; // tests
  const StreakBadgesCard(
      {super.key,
      required this.streak,
      required this.best,
      required this.badges,
      required this.ready,
      required this.seenKey,
      this.store});

  @override
  State<StreakBadgesCard> createState() => _StreakBadgesCardState();
}

class _StreakBadgesCardState extends State<StreakBadgesCard> {
  bool _checking = false;
  DeviceStore get _store => widget.store ?? DeviceStore.instance;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  @override
  void didUpdateWidget(StreakBadgesCard old) {
    super.didUpdateWidget(old);
    _check();
  }

  /// Celebrates badges unlocked since the last look, once: the ids are saved before the moment shows. Only while
  /// the Profile tab is showing (hidden tabs have tickers off), so it never pops up over another screen.
  Future<void> _check() async {
    if (!widget.ready || _checking || !TickerMode.valuesOf(context).enabled) return;
    _checking = true;
    try {
      final seen = {...?(await _store.get<List<dynamic>>(widget.seenKey))?.whereType<String>()};
      final fresh = newlyUnlocked(widget.badges, seen);
      if (fresh.isEmpty || !mounted) return;
      await _store.set(widget.seenKey, [...seen, for (final b in fresh) b.id.name]);
      if (!mounted) return;
      await showBadgeUnlocked(context, fresh);
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final s = widget.streak;
    final unlocked = widget.badges.where((b) => b.unlocked).length;
    return SettingsGroup(
      label: 'Streak and badges',
      padding: const EdgeInsets.all(Space.m),
      // One child: SettingsGroup draws a hairline between children, which is for lists of rows, not this card.
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          container: true,
          label: s == 0 ? 'No streak yet' : '$s-day streak${widget.best > s ? ', best ${widget.best} days' : ''}',
          excludeSemantics: true,
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: s > 0 ? cs.secondaryContainer : cs.surfaceContainerHighest, shape: BoxShape.circle),
              child: Icon(s > 0 ? Icons.local_fire_department : Icons.local_fire_department_outlined,
                  color: s > 0 ? cs.onSecondaryContainer : cs.onSurfaceVariant),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s == 0 ? 'No streak yet' : s == 1 ? '1-day streak' : '$s-day streak',
                    style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  s == 0
                      ? 'Save a receipt today to start one'
                      : widget.best > s
                          ? 'Best so far: ${widget.best} days'
                          : 'Your best yet. Keep it going tomorrow',
                  style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: Space.m),
        Text('$unlocked of ${widget.badges.length} badges', style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [for (final b in widget.badges) BadgeTile(b)],
        ),
        ]),
      ],
    );
  }
}

/// One badge: a coloured circle when unlocked, greyed when locked. Tapping shows how to get it (or that it's yours).
class BadgeTile extends StatelessWidget {
  final KeihiBadge badge;
  const BadgeTile(this.badge, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final b = badge;
    return Semantics(
      button: true,
      label: b.unlocked ? '${b.title}, unlocked' : '${b.title}, locked. ${b.hint}',
      excludeSemantics: true,
      child: SizedBox(
        width: 88,
        child: InkWell(
          borderRadius: Radii.small,
          onTap: () => showSnack(context, b.unlocked ? '${b.title}: unlocked' : '${b.title}: ${b.hint}'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Column(children: [
                BadgeMedal(b),
                const SizedBox(height: Space.xs),
                Text(b.title,
                    textAlign: TextAlign.center,
                    style: tt.labelSmall?.copyWith(
                        color: b.unlocked ? cs.onSurface : cs.onSurfaceVariant,
                        fontWeight: b.unlocked ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The round badge drawing; a small lock on locked ones.
class BadgeMedal extends StatelessWidget {
  final KeihiBadge badge;
  final double size;
  const BadgeMedal(this.badge, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final on = badge.unlocked;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? cs.secondaryContainer : cs.surfaceContainerHighest,
            border: Border.all(color: on ? cs.primary : cs.outlineVariant, width: 2),
          ),
          child: Icon(badge.icon,
              size: size * 0.5, color: on ? cs.onSecondaryContainer : cs.onSurfaceVariant.withValues(alpha: 0.6)),
        ),
        if (!on)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: cs.surfaceContainerLow, shape: BoxShape.circle),
              child: Icon(Icons.lock, size: size * 0.3, color: cs.onSurfaceVariant),
            ),
          ),
      ]),
    );
  }
}

/// The "just unlocked" moment: the happy mascot and the new badges popping in. With reduce animations it shows at
/// once. Dismissed with "Nice" or the back button; nothing waits on it.
Future<void> showBadgeUnlocked(BuildContext context, List<KeihiBadge> fresh) => showDialog<void>(
      context: context,
      builder: (c) {
        final tt = Theme.of(c).textTheme;
        final reduce = MediaQuery.disableAnimationsOf(c);
        final one = fresh.length == 1;
        Widget pop(Widget child, int i) => reduce
            ? child
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Motion.medium + Duration(milliseconds: 80 * i),
                curve: Curves.elasticOut,
                builder: (_, v, w) => Transform.scale(scale: 0.4 + 0.6 * v, child: w),
                child: child,
              );
        return AlertDialog(
          icon: const ExcludeSemantics(child: Mascot(size: 80, expression: MascotExpression.happy)),
          title: Text(one ? 'Badge unlocked' : '${fresh.length} badges unlocked', textAlign: TextAlign.center),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(alignment: WrapAlignment.center, spacing: Space.m, runSpacing: Space.m, children: [
                for (var i = 0; i < fresh.length; i++)
                  pop(
                      SizedBox(
                        width: 96,
                        child: Column(children: [
                          ExcludeSemantics(child: BadgeMedal(fresh[i], size: 64)),
                          const SizedBox(height: Space.xs),
                          Text(fresh[i].title,
                              textAlign: TextAlign.center, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      i),
              ]),
            ]),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Nice'))],
        );
      },
    );
