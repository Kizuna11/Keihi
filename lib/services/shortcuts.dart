// Home-screen shortcuts (long press on the app icon): "Scan receipt" and "Add expense", using quick_actions.
import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

enum AppShortcut { scanReceipt, addExpense }

/// The shortcut types registered with Android; they must stay the same between versions.
const kShortcutTypes = {AppShortcut.scanReceipt: 'scan_receipt', AppShortcut.addExpense: 'add_expense'};

/// The shortcut for a type Android sends back, or null for an unknown one.
AppShortcut? shortcutOf(String? type) {
  for (final e in kShortcutTypes.entries) {
    if (e.value == type) return e.key;
  }
  return null;
}

/// The shortcut the user picked and the app hasn't handled yet. It waits here while the user logs in;
/// HomeShell handles it once the app is open and sets it back to null.
final pendingShortcut = ValueNotifier<AppShortcut?>(null);

/// Registers the shortcuts and listens for a tap. Called once at start-up; errors are ignored (the app works
/// without shortcuts, and they do nothing below Android 7.1).
Future<void> setUpShortcuts() async {
  try {
    const quickActions = QuickActions();
    await quickActions.initialize((type) => pendingShortcut.value = shortcutOf(type));
    await quickActions.setShortcutItems([
      ShortcutItem(type: kShortcutTypes[AppShortcut.scanReceipt]!, localizedTitle: 'Scan receipt'),
      ShortcutItem(type: kShortcutTypes[AppShortcut.addExpense]!, localizedTitle: 'Add expense'),
    ]);
  } catch (e) {
    debugPrint('Shortcuts not set up: $e');
  }
}
