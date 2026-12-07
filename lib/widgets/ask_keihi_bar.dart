// The "Ask Keihi" search-style bar at the top of the Ledger; it opens the Ask Keihi chat.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'motion.dart';

class AskKeihiBar extends StatelessWidget {
  final VoidCallback onTap;
  const AskKeihiBar({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
      child: Semantics(
        button: true,
        label: 'Ask Keihi about your spending',
        excludeSemantics: true,
        child: PressScale(
          scale: 0.98,
          child: Material(
            color: cs.surfaceContainerHigh,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                  child: Row(children: [
                    Icon(Icons.auto_awesome_outlined, color: cs.primary),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Text('Ask Keihi about your spending',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                    ),
                    Icon(Icons.search, color: cs.onSurfaceVariant),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
