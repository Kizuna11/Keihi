// Colours and icons for categories, payment methods and tax reliefs, shared across screens.
import 'package:flutter/material.dart';

const _catColors = {
  'Food': Colors.orange,
  'Transport': Colors.blue,
  'Shopping': Colors.purple,
  'Entertainment': Colors.pink,
  'Others': Colors.grey,
};

// Custom and AI-suggested categories get a stable colour from their name.
const _extraColors = [
  Colors.teal, Colors.indigo, Colors.brown, Colors.cyan, Colors.green,
  Colors.red, Colors.amber, Colors.deepOrange, Colors.blueGrey, Colors.lightBlue,
];

Color categoryColor(String c) =>
    _catColors[c] ?? _extraColors[c.toLowerCase().codeUnits.fold(0, (a, b) => (a * 31 + b) & 0xffffff) % _extraColors.length];

// Keys are lower case so AI suggestions match whatever their capitalisation.
const _catIcons = {
  'food': Icons.restaurant,
  'transport': Icons.directions_car,
  'shopping': Icons.shopping_bag,
  'entertainment': Icons.movie,
  'others': Icons.category,
  'groceries': Icons.shopping_cart,
  'petrol': Icons.local_gas_station,
  'fuel': Icons.local_gas_station,
  'bills': Icons.receipt,
  'utilities': Icons.bolt,
  'health': Icons.medical_services,
  'medical': Icons.medical_services,
  'education': Icons.school,
  'personal care': Icons.spa,
  'beauty': Icons.face,
  'home': Icons.home,
  'household': Icons.home,
  'travel': Icons.flight,
  'coffee': Icons.local_cafe,
  'drinks': Icons.local_cafe,
  'gifts': Icons.card_giftcard,
  'pets': Icons.pets,
  'fitness': Icons.fitness_center,
  'sports': Icons.sports_soccer,
  'subscriptions': Icons.subscriptions,
  'parking': Icons.local_parking,
  'toll': Icons.toll,
  'phone': Icons.phone_android,
  'insurance': Icons.shield,
  'charity': Icons.volunteer_activism,
  'kids': Icons.child_care,
  'electronics': Icons.devices,
  'clothing': Icons.checkroom,
};

IconData categoryIcon(String c) => _catIcons[c.toLowerCase()] ?? Icons.label_outline;

const _paymentIcons = {
  'Cash': Icons.payments,
  'Debit/Credit card': Icons.credit_card,
  'DuitNow QR': Icons.qr_code,
  'Online banking': Icons.account_balance,
  'Other': Icons.more_horiz,
};

IconData paymentIcon(String p) => _paymentIcons[p] ?? Icons.account_balance_wallet; // e-wallets

const _reliefIcons = {
  'Lifestyle': Icons.menu_book,
  'Sports': Icons.sports_tennis,
  'Medical': Icons.medical_services,
  'Parents medical': Icons.elderly,
  'Disability equipment': Icons.accessible,
  'Education': Icons.school,
  'Childcare': Icons.child_care,
  'Breastfeeding': Icons.baby_changing_station,
  'Tourism': Icons.attractions,
  'EV & home': Icons.ev_station,
  'Insurance': Icons.shield,
};

IconData reliefIcon(String key) => _reliefIcons[key] ?? Icons.volunteer_activism;

/// A category's icon in the category's colour, as used on chips and in lists.
class CategoryIcon extends StatelessWidget {
  final String category;
  const CategoryIcon(this.category, {super.key});

  @override
  Widget build(BuildContext context) => Icon(categoryIcon(category), size: 18, color: categoryColor(category));
}

/// Round, lightly tinted avatar with the category's icon, at the start of a list row.
class CategoryAvatar extends StatelessWidget {
  final String category;
  const CategoryAvatar(this.category, {super.key});

  @override
  Widget build(BuildContext context) => CircleAvatar(
        backgroundColor: categoryColor(category).withValues(alpha: 0.15),
        child: Icon(categoryIcon(category), color: categoryColor(category)),
      );
}
