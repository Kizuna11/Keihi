// Form feedback shared by the login and change-password screens: a red error box and a button spinner.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Full-width red box with an error icon and [message].
class ErrorBanner extends StatelessWidget {
  final String message;
  const ErrorBanner(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(color: cs.errorContainer, borderRadius: Radii.small),
      child: Row(children: [
        Icon(Icons.error_outline, color: cs.onErrorContainer),
        const SizedBox(width: Space.s),
        Expanded(child: Text(message, style: TextStyle(color: cs.onErrorContainer))),
      ]),
    );
  }
}

/// Small spinner shown inside a button while its action runs.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2));
}
