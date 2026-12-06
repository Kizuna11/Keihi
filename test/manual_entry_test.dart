// Tests for the quick "Add expense" form check (validateManualEntry).
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/services/manual_entry.dart';

void main() {
  test('an empty amount is refused', () {
    expect(validateManualEntry(amount: '', name: 'Lunch'), 'Enter the amount');
    expect(validateManualEntry(amount: '   ', name: 'Lunch'), 'Enter the amount');
  });

  test('an amount that is not a number is refused', () {
    expect(validateManualEntry(amount: 'abc', name: 'Lunch'), contains('number'));
  });

  test('a zero amount is refused', () {
    expect(validateManualEntry(amount: '0', name: 'Lunch'), 'The amount must be more than zero');
    expect(validateManualEntry(amount: '0.00', name: 'Lunch'), 'The amount must be more than zero');
  });

  test('a negative amount is refused', () {
    expect(validateManualEntry(amount: '-5', name: 'Lunch'), 'The amount must be more than zero');
  });

  test('an empty store or item name is refused', () {
    expect(validateManualEntry(amount: '12.50', name: ''), 'Enter the store or item name');
    expect(validateManualEntry(amount: '12.50', name: '  '), 'Enter the store or item name');
  });

  test('a valid entry passes', () {
    expect(validateManualEntry(amount: '12.50', name: 'Nasi lemak'), isNull);
    expect(validateManualEntry(amount: ' 3 ', name: 'Parking'), isNull);
  });
}
