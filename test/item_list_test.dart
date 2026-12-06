// Widget tests for the review screen's item list: item discounts shown next to the price.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/screens/scan/review_sections.dart';

Widget _list(List<TxnItem> items) => MaterialApp(
  home: Scaffold(
    body: ItemList(items: items, reliefRemembered: false, onEdit: (_) {}, onRemove: (_) {}),
  ),
);

void main() {
  testWidgets('a discounted item shows the price before, the discount and the price paid', (t) async {
    await t.pumpWidget(_list(const [TxnItem(name: 'Spicy Chiki Cheese Burger', price: 4.95, discount: 4.95)]));
    expect(find.text('Discount -RM 4.95'), findsOneWidget);
    expect(find.text('RM 9.90'), findsOneWidget);
    expect(find.text('RM 4.95'), findsWidgets); // the price paid, and "Items add up to"
  });

  testWidgets('an item without a discount shows only its price', (t) async {
    await t.pumpWidget(_list(const [TxnItem(name: 'Milo', price: 5)]));
    expect(find.textContaining('Discount'), findsNothing);
  });
}
