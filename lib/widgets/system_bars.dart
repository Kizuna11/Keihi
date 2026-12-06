// Sets the status bar and Android navigation bar icons for a screen: dark over light backgrounds, light in dark mode.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/keihi_theme.dart';

/// Wraps a tab's screen so the system bars suit what is under them: [over] when given (e.g. the Ledger's header,
/// which runs under the status bar), otherwise the page background. App bars on top set the same style.
class SystemBars extends StatelessWidget {
  final Color? over;
  final Widget child;
  const SystemBars({super.key, this.over, required this.child});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsOver(over ?? Theme.of(context).scaffoldBackgroundColor),
        child: child,
      );
}
