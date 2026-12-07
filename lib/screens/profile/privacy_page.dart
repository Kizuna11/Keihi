// Privacy screen (from Settings): the same privacy notice as before the first scan, as grouped cards under a large title.
import 'package:flutter/material.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/large_title.dart';
import '../../widgets/privacy_notice.dart';
import '../../widgets/settings_group.dart';

/// Each point of [kPrivacyPoints], word for word, under its own short heading (shown in capitals), with the same
/// icons as before. Every point appears once.
const kPrivacyGroups = <(String, List<(IconData, int)>)>[
  ('When you scan', [(Icons.auto_awesome_outlined, 0), (Icons.currency_exchange, 1)]),
  ('Stays on your phone', [(Icons.phone_android_outlined, 2)]),
  ('Saved online', [(Icons.cloud_outlined, 3)]),
  ("We don't keep", [(Icons.notes_outlined, 4)]),
  ('When you ask Keihi', [(Icons.auto_awesome_outlined, 5)]),
  ('Your choice', [(Icons.delete_outline, 6)]),
];

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LargeTitlePage(
      title: 'Privacy',
      subtitle: 'What happens to your receipt photos and details',
      children: [
        for (final (label, points) in kPrivacyGroups)
          SettingsGroup(label: label, children: [
            for (final (icon, i) in points)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.m),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: Radii.small),
                      child: SizedBox.square(dimension: 40, child: Icon(icon, size: 22, color: cs.onSecondaryContainer)),
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(child: Text(kPrivacyPoints[i], style: Theme.of(context).textTheme.bodyLarge)),
                ]),
              ),
          ]),
      ],
    );
  }
}
