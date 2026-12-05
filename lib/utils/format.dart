// Text formatting for money, quantities, dates and counts, so every screen shows them the same way.

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];

/// "Nov" for 11.
String shortMonthName(int month) => monthNames[month - 1].substring(0, 3);

String formatMoney(double v) => 'RM ${v.toStringAsFixed(2)}';
String formatDay(DateTime d) => '${d.day} ${shortMonthName(d.month)} ${d.year}';
String formatAmountInput(double? v) => v == null ? '' : v.toStringAsFixed(2);
String formatQuantity(double q) => q == q.roundToDouble() ? '${q.toInt()}' : '$q';
String monthLabel(DateTime m) => '${monthNames[m.month - 1]} ${m.year}';

/// "1 receipt", "3 receipts".
String plural(int count, String word) => '$count $word${count == 1 ? '' : 's'}';

/// The store name, or a placeholder when the receipt had none.
String storeLabel(String name) => name.isEmpty ? '(no store name)' : name;
