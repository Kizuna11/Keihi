// Small shared UI actions: snackbars, the confirm and "new category" sheets, and opening a page.
import 'package:flutter/material.dart';
import 'sheet.dart';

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

/// A "[confirmLabel] / Cancel" bottom sheet. True only when the user pressed [confirmLabel].
/// [destructive] shows the confirm button in the error colour (delete, forget).
Future<bool> confirmDialog(BuildContext context,
        {required String title, String? body, required String confirmLabel, bool destructive = false}) async =>
    await showKeihiSheet<bool>(
      context,
      builder: (c) => SheetBody(
        title: title,
        body: body == null ? null : Text(body),
        actions: [
          FilledButton(
              style: destructive ? destructiveStyle(c) : null,
              onPressed: () => confirmSheet(c, true),
              child: Text(confirmLabel)),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        ],
      ),
    ) ==
    true;

/// Asks for a new category name. Returns the user's existing spelling if it matches one.
Future<String?> askCategory(BuildContext context, List<String> existing) async {
  final ctl = TextEditingController();
  final name = await showKeihiSheet<String>(
    context,
    builder: (c) => SheetBody(
      title: 'New category',
      body: TextField(
        controller: ctl,
        autofocus: true,
        maxLength: 24,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'e.g. Groceries, Bills, Health'),
        onSubmitted: (v) => confirmSheet(c, v),
      ),
      actions: [
        FilledButton(onPressed: () => confirmSheet(c, ctl.text), child: const Text('Add')),
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
      ],
    ),
  );
  final n = name?.trim() ?? '';
  if (n.isEmpty) return null;
  return existing.firstWhere((k) => k.toLowerCase() == n.toLowerCase(), orElse: () => n);
}
