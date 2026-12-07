// The Ledger's greeting: the photo, "Good morning, Aina" by device time, a subline from the user's own data, and the mascot in a matching mood.
import 'package:flutter/material.dart';
import '../models/greetings.dart';
import '../models/txn.dart';
import '../theme/keihi_theme.dart';
import 'coin_pop.dart';
import 'mascot.dart';
import 'profile_avatar.dart';

MascotExpression mascotFor(GreetingMood m) => switch (m) {
      GreetingMood.happy => MascotExpression.happy,
      GreetingMood.calm => MascotExpression.idle,
      GreetingMood.worried => MascotExpression.worried,
      GreetingMood.sleepy => MascotExpression.sleepy,
    };

/// Animates in (a short fade and slide) once per app open, not on every rebuild, and picks the greeting again when
/// the app comes back to the front (so it moves from "Good afternoon" to "Good evening" while it is open).
class HomeGreeting extends StatefulWidget {
  final Map<String, dynamic>? profile;
  final List<Txn> all;
  final double budget;
  final Color foreground, mutedForeground;

  /// The clock, for tests.
  final DateTime Function() now;
  const HomeGreeting(
      {super.key,
      required this.profile,
      required this.all,
      required this.budget,
      required this.foreground,
      required this.mutedForeground,
      this.now = DateTime.now});

  /// Whether the entrance has played in this run of the app.
  static bool played = false;

  @override
  State<HomeGreeting> createState() => _HomeGreetingState();
}

class _HomeGreetingState extends State<HomeGreeting> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
  late DayPart _part = dayPartOf(widget.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HomeGreeting.played || MediaQuery.disableAnimationsOf(context)) {
      _in.value = 1;
    } else if (!_in.isAnimating && _in.value == 0) {
      HomeGreeting.played = true;
      _in.forward();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final part = dayPartOf(widget.now());
    if (part != _part) setState(() => _part = part);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final name = (widget.profile?['name'] ?? '') as String;
    final greeting = greetingFor(now, name);
    final sub = sublineFor(all: widget.all, budget: widget.budget, now: now);
    final mood = mascotFor(greetingMood(sub.kind, now));
    final tt = Theme.of(context).textTheme;
    final a = CurvedAnimation(parent: _in, curve: Motion.curve);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Row(children: [
        ExcludeSemantics(
          child: Padding(padding: const EdgeInsets.all(Space.xs), child: ProfileAvatar(widget.profile, radius: 22)),
        ),
        const SizedBox(width: Space.s),
        Expanded(
          child: Semantics(
            label: '$greeting. ${sub.text}',
            excludeSemantics: true,
            child: FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: a.drive(Tween(begin: const Offset(0, 0.25), end: Offset.zero)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(greeting, style: tt.titleLarge?.copyWith(color: widget.foreground)),
                  Text(sub.text, style: tt.bodyMedium?.copyWith(color: widget.mutedForeground)),
                ]),
              ),
            ),
          ),
        ),
        // Happy for a moment when a save's coin lands, otherwise the greeting's mood (decoration only).
        ValueListenableBuilder<bool>(
          valueListenable: CoinPop.celebrating,
          builder: (_, happy, _) => Mascot(size: 40, expression: happy ? MascotExpression.happy : mood),
        ),
      ]),
    );
  }
}
