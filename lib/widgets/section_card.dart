// A rounded card with a title row, used for each section on the dashboard and profile pages.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Rounded card with a title, used for each dashboard section.
class SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const SectionCard({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
        child: Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ?trailing,
            ]),
            const SizedBox(height: Space.s),
            child,
          ]),
        ),
      );
}
