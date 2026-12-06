// Small shared UI actions: snackbars, the confirm and "new category" dialogs, and opening a page.
import 'package:flutter/material.dart';

/// Shows a short message at the bottom of the screen, with an optional action such as Undo.
/// Returns the controller, so a caller can see how the snack bar closed (e.g. whether Undo was pressed).
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnack(BuildContext context, String message,
        {String? actionLabel, VoidCallback? onAction}) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ));

/// Pushes [page] on top of the current one.
Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// A "Cancel / [confirmLabel]" dialog. True only when the user pressed [confirmLabel].
Future<bool> confirmDialog(BuildContext context,
        {required String title, String? body, required String confirmLabel}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(confirmLabel)),
        ],
      ),
    ) ==
    true;

/// Asks for a new category name. Returns the user's existing spelling if it matches one.
Future<String?> askCategory(BuildContext context, List<String> existing) async {
  final ctl = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('New category'),
      content: TextField(
        controller: ctl,
        autofocus: true,
        maxLength: 24,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'e.g. Groceries, Bills, Health'),
        onSubmitted: (v) => Navigator.pop(c, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Add')),
      ],
    ),
  );
  final n = name?.trim() ?? '';
  if (n.isEmpty) return null;
  return existing.firstWhere((k) => k.toLowerCase() == n.toLowerCase(), orElse: () => n);
}
