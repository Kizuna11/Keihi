// UC07 (manual entry): checks the quick "Add expense" form before it is saved. Plain Dart, no AI or OCR.

/// Why the entry can't be saved, or null if it can. [amount] is the text typed in the amount field.
String? validateManualEntry({required String amount, required String name}) {
  final value = double.tryParse(amount.trim());
  if (amount.trim().isEmpty) return 'Enter the amount';
  if (value == null) return 'Enter the amount as a number, e.g. 12.50';
  if (value <= 0) return 'The amount must be more than zero';
  if (name.trim().isEmpty) return 'Enter the store or item name';
  return null;
}
