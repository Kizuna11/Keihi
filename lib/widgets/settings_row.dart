// A grouped settings row: an icon on a tinted rounded tile, a title, an optional subtitle and a chevron.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'motion.dart';

class SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Shown in the error colour, without a chevron (delete account).
  final bool destructive;
  const SettingsRow(
      {super.key, required this.icon, required this.title, this.subtitle, required this.onTap, this.destructive = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = destructive ? cs.error : cs.onSurface;
    // Shrinks a touch while pressed (PressScale); at least 56 dp tall.
    return PressScale(
      scale: 0.98,
      child: ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 56,
      leading: DecoratedBox(
        decoration: BoxDecoration(
            color: destructive ? cs.errorContainer : cs.secondaryContainer, borderRadius: Radii.small),
        child: SizedBox.square(
            dimension: 40, child: Icon(icon, size: 22, color: destructive ? cs.onErrorContainer : cs.onSecondaryContainer)),
      ),
      title: Text(title, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: destructive ? null : Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
      onTap: onTap,
    ),
    );
  }
}
