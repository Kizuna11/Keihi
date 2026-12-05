// UC03: dismissible capture tips on the scan screen; the choice is kept in the user's Firestore profile.
import 'package:flutter/material.dart';
import '../../services/repo.dart';

/// Profile field that remembers the user closed the tips (like themeMode, it is a display preference).
const kHideScanTipsField = 'hideScanTips';

const _tips = [
  'Lay the receipt on a flat, dark surface',
  'Use even light, without shadows or flash glare',
  'Fill the frame with the whole receipt, including the total',
  'Hold the phone steady until the scanner captures it',
];

/// The tips card, or a small "Show scan tips" link once the user has closed it.
class ScanTipsCard extends StatelessWidget {
  const ScanTipsCard({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>>(
        stream: Repo.profile(),
        builder: (c, s) {
          if (!s.hasData) return const SizedBox.shrink();
          if (s.data![kHideScanTipsField] == true) {
            return Center(
              child: TextButton.icon(
                onPressed: () => Repo.saveProfile({kHideScanTipsField: false}),
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: const Text('Show scan tips'),
              ),
            );
          }
          return const _Tips();
        },
      );
}

class _Tips extends StatelessWidget {
  const _Tips();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.lightbulb_outline, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Tips for a good scan', style: Theme.of(context).textTheme.titleSmall)),
          IconButton(
            tooltip: 'Hide tips',
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => Repo.saveProfile({kHideScanTipsField: true}),
          ),
        ]),
        for (final tip in _tips)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check, size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(tip)),
            ]),
          ),
      ]),
    );
  }
}
