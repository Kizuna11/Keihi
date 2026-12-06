// Filled, borderless input style for short forms on a card (Profile's Details): a soft neutral fill and 14 dp corners.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Corner radius of a soft field.
const softFieldRadius = BorderRadius.all(Radius.circular(14));

/// A filled field with no outline: one step darker than the card it sits on. Focus still shows as a 2 dp accent
/// outline (you can see which field you are typing in), and an error as an outline in the error colour.
InputDecoration softFieldDecoration(BuildContext context,
    {required String label, Widget? prefixIcon, BoxConstraints? prefixIconConstraints, String? helperText}) {
  final cs = Theme.of(context).colorScheme;
  const none = OutlineInputBorder(borderRadius: softFieldRadius, borderSide: BorderSide.none);
  OutlineInputBorder line(Color c) =>
      OutlineInputBorder(borderRadius: softFieldRadius, borderSide: BorderSide(color: c, width: 2));
  return InputDecoration(
    labelText: label,
    helperText: helperText,
    prefixIcon: prefixIcon,
    prefixIconConstraints: prefixIconConstraints,
    filled: true,
    fillColor: cs.surfaceContainerHigh,
    border: none,
    enabledBorder: none,
    disabledBorder: none,
    focusedBorder: line(cs.primary),
    errorBorder: line(cs.error),
    focusedErrorBorder: line(cs.error),
  );
}

/// "RM" in front of an amount field, always showing (a prefix text only shows once the field has focus).
class RmPrefix extends StatelessWidget {
  const RmPrefix({super.key});

  static const constraints = BoxConstraints(minWidth: 48, minHeight: 48);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: Space.m, right: Space.s),
        child: Text('RM',
            style: money(Theme.of(context).textTheme.titleMedium)
                ?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}
