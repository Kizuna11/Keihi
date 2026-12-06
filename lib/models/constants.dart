// Fixed lists the whole app shares: built-in categories, payment methods and theme colours.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

/// Built-in categories every user starts with. Users and Gemini can add more
/// (stored in the profile as `customCategories`).
const kCategories = ['Food', 'Transport', 'Shopping', 'Entertainment', 'Others'];

/// Common ways Malaysians pay. '' in a Txn means not known.
const kPayments = [
  'Cash',
  'Debit/Credit card',
  "Touch 'n Go eWallet",
  'DuitNow QR',
  'GrabPay',
  'Boost',
  'ShopeePay',
  'Online banking',
  'Other',
];

/// Theme colours the user can pick on the Profile page (stored as `themeColor`). Yellow, the brand colour of the
/// app icon, is the default when nothing is stored.
const kDefaultThemeColor = 'Yellow';
const kThemeColors = <String, Color>{
  'Yellow': KeihiColors.yellow,
  'Teal': Colors.teal,
  'Indigo': Colors.indigo,
  'Pink': Colors.pink,
  'Orange': Colors.deepOrange,
  'Green': Colors.green,
  'Purple': Colors.deepPurple,
};

/// Stored as `themeMode` in the profile: 'system', 'light' or 'dark'.
ThemeMode themeModeOf(Object? v) =>
    ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
