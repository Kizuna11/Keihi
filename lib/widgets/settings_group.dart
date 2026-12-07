// A settings section: a small uppercase label over one card of rows separated by hairlines (Settings, Appearance, Privacy).
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

class SettingsGroup extends StatelessWidget {
  final String? label; // shown in capitals; null for a card without a label
  final List<Widget> children;

  /// Inner padding of the card. Rows bring their own height, so they only need it at the sides.
  final EdgeInsetsGeometry padding;
  const SettingsGroup(
      {super.key, this.label, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: Space.m)});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.s),
            child: Semantics(
              header: true,
              child: Text(label!.toUpperCase(),
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
            ),
          ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: padding,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 56, color: cs.outlineVariant.withValues(alpha: 0.6)),
                children[i],
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
