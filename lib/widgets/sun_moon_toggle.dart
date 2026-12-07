// The light / dark toggle: a track with a sun or moon thumb that springs across, and the Settings and Appearance row built around it.
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import '../theme/keihi_theme.dart';
import 'motion.dart';

/// A 64 × 36 track (inside a 48 dp touch target) with a round thumb: a sun on the left when [dark] is false, a
/// moon on the right when it is true. The thumb springs across (see [Springs.snappy]); with reduced animations
/// it jumps.
class SunMoonToggle extends StatefulWidget {
  final bool dark;
  final ValueChanged<bool> onChanged;
  const SunMoonToggle({super.key, required this.dark, required this.onChanged});

  static const width = 64.0, height = 36.0, thumb = 28.0;

  @override
  State<SunMoonToggle> createState() => _SunMoonToggleState();
}

class _SunMoonToggleState extends State<SunMoonToggle> with SingleTickerProviderStateMixin {
  // 0 = light (left), 1 = dark (right). Unbounded so the spring can overshoot a little.
  late final _c = AnimationController.unbounded(vsync: this, value: widget.dark ? 1 : 0);

  @override
  void didUpdateWidget(SunMoonToggle old) {
    super.didUpdateWidget(old);
    if (old.dark == widget.dark) return;
    final to = widget.dark ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = to;
    } else {
      _c.animateWith(SpringSimulation(Springs.snappy, _c.value, to, _c.velocity));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      toggled: widget.dark,
      label: 'Dark mode',
      onTap: () => widget.onChanged(!widget.dark),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onChanged(!widget.dark),
        child: SizedBox(
          width: SunMoonToggle.width,
          height: 48,
          child: Center(
            child: AnimatedBuilder(
              animation: _c,
              builder: (c, _) {
                final v = _c.value;
                final t = v.clamp(0.0, 1.0);
                const pad = (SunMoonToggle.height - SunMoonToggle.thumb) / 2;
                const travel = SunMoonToggle.width - SunMoonToggle.thumb - pad * 2;
                return Container(
                  width: SunMoonToggle.width,
                  height: SunMoonToggle.height,
                  decoration: BoxDecoration(
                    color: Color.lerp(cs.surfaceContainerHighest, cs.primary, t),
                    borderRadius: BorderRadius.circular(SunMoonToggle.height / 2),
                  ),
                  child: Stack(children: [
                    Positioned(
                      left: pad + travel * v,
                      top: pad,
                      child: Container(
                        width: SunMoonToggle.thumb,
                        height: SunMoonToggle.thumb,
                        decoration: BoxDecoration(
                          color: Color.lerp(Colors.white, cs.onPrimary, t),
                          shape: BoxShape.circle,
                          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))],
                        ),
                        // The sun turns and fades into the moon halfway across.
                        child: Transform.rotate(
                          angle: t * 3.1416,
                          child: Icon(t < 0.5 ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                              size: 18,
                              color: t < 0.5 ? KeihiColors.coin : cs.primary),
                        ),
                      ),
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// "Light mode / Tap to go dark" (or the other way round) with the toggle. The whole row is the touch target.
/// It shows the mode on screen now, so with "Match phone" it reads the phone's current setting.
class ThemeModeRow extends StatelessWidget {
  final bool dark;
  final ValueChanged<bool> onChanged;
  const ThemeModeRow({super.key, required this.dark, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 64,
        onTap: () => onChanged(!dark),
        leading: DecoratedBox(
          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: Radii.small),
          child: SizedBox.square(
              dimension: 40,
              child: Icon(dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                  size: 22, color: cs.onPrimaryContainer)),
        ),
        title: Text(dark ? 'Dark mode' : 'Light mode', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(dark ? 'Tap to go light' : 'Tap to go dark'),
        trailing: SunMoonToggle(dark: dark, onChanged: onChanged),
      ),
    );
  }
}
