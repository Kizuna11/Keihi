// Keihi's modal bottom sheets: drag handle, rounded top, a light blur and dim behind, keyboard-aware, with a light haptic on confirm.
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/keihi_theme.dart';

/// Shows [builder] in a modal bottom sheet. The page behind is dimmed and lightly blurred (the blur fades in and
/// out with the sheet). [tall] gives a nearly full-height sheet for a whole form (e.g. Add expense).
Future<T?> showKeihiSheet<T>(BuildContext context, {required WidgetBuilder builder, bool tall = false}) {
  final navigator = Navigator.of(context);
  final cs = Theme.of(context).colorScheme;
  final localizations = MaterialLocalizations.of(context);
  return navigator.push(_BlurSheetRoute<T>(
    builder: tall ? (c) => FractionallySizedBox(heightFactor: 0.94, child: builder(c)) : builder,
    capturedThemes: InheritedTheme.capture(from: context, to: navigator.context),
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: tall ? cs.surface : null,
    barrierLabel: localizations.scrimOnTapHint(localizations.bottomSheetLabel),
    barrierOnTapHint: localizations.scrimOnTapHint(localizations.bottomSheetLabel),
    modalBarrierColor: KeihiColors.charcoal.withValues(alpha: 0.32),
  ));
}

class _BlurSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _BlurSheetRoute({
    required super.builder,
    required super.capturedThemes,
    required super.isScrollControlled,
    required super.useSafeArea,
    required super.showDragHandle,
    required super.barrierLabel,
    required super.barrierOnTapHint,
    required super.modalBarrierColor,
    super.backgroundColor,
  });

  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    return Stack(fit: StackFit.expand, children: [
      // The blur follows the sheet's own animation, so it is instant when animations are turned off.
      AnimatedBuilder(
        animation: animation!,
        builder: (c, _) {
          final sigma = 4 * animation!.value;
          return sigma <= 0
              ? const SizedBox.expand()
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: const SizedBox.expand());
        },
      ),
      barrier,
    ]);
  }
}

/// Closes the sheet with [value] after a light haptic. For the confirming action of a sheet.
void confirmSheet<T>(BuildContext context, [T? value]) {
  HapticFeedback.lightImpact();
  Navigator.pop(context, value);
}

/// The standard sheet layout: optional icon, a title, the body, then full-width actions stacked with the main
/// one first. The text scrolls when it is long or large, the buttons stay in view, and it moves up with the keyboard.
class SheetBody extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading; // instead of [icon], e.g. the mascot
  final Widget? titleWidget; // instead of [title], e.g. the month picker's year row
  final String? title;
  final Widget? body;
  final List<Widget> actions;
  const SheetBody(
      {super.key,
      this.icon,
      this.iconColor,
      this.leading,
      this.title,
      this.titleWidget,
      this.body,
      this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // The text scrolls when it is long or very large; the buttons below it always stay in view.
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (leading != null) ...[
                Center(child: leading!),
                const SizedBox(height: Space.s),
              ] else if (icon != null) ...[
                Icon(icon, size: 32, color: iconColor ?? Theme.of(context).colorScheme.primary),
                const SizedBox(height: Space.s),
              ],
              if (titleWidget != null)
                titleWidget!
              else if (title != null)
                Text(title!,
                    style: tt.headlineSmall,
                    textAlign: icon == null && leading == null ? TextAlign.start : TextAlign.center),
              if (body != null) ...[
                const SizedBox(height: Space.m),
                DefaultTextStyle.merge(style: tt.bodyLarge, child: body!),
              ],
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.l),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: Space.s),
              actions[i],
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Filled button in the error colours, for a confirm that deletes or forgets something.
ButtonStyle destructiveStyle(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError);
}
