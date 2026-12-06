// Tests for the home-screen shortcut types (shortcutOf).
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/services/shortcuts.dart';

void main() {
  test('each registered type maps back to its shortcut', () {
    expect(shortcutOf('scan_receipt'), AppShortcut.scanReceipt);
    expect(shortcutOf('add_expense'), AppShortcut.addExpense);
  });

  test('an unknown or missing type is ignored', () {
    expect(shortcutOf('something_else'), isNull);
    expect(shortcutOf(null), isNull);
  });

  test('every shortcut has a unique type', () {
    expect(kShortcutTypes.keys, AppShortcut.values);
    expect(kShortcutTypes.values.toSet().length, AppShortcut.values.length);
  });
}
