// Privacy screen (from Settings): the same privacy notice as before the first scan, as grouped cards under a large title.
import 'package:flutter/material.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/large_title.dart';
import '../../widgets/privacy_notice.dart';
import '../../widgets/settings_group.dart';

/// Each point of [kPrivacyPoints], word for word, grouped by what it is about. Every point appears once.
const kPrivacyGroups = <(String, List<(IconData, int)>)>[
  ('Reading a receipt', [(Icons.auto_awesome_outlined, 0)]),
  ('What is kept', [(Icons.phone_android_outlined, 1), (Icons.cloud_outlined, 2), (Icons.notes_outlined, 3)]),
  ('Ask Keihi and insights', [(Icons.auto_awesome_outlined, 5)]),
  ('Your choice', [(Icons.delete_outline, 4)]),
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
                      decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: Radii.small),
                      child: SizedBox.square(dimension: 40, child: Icon(icon, size: 22, color: cs.onPrimaryContainer)),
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
