// Category icon widgets (colours and icons come from theme/category_style.dart), plus payment and tax relief icons.
import 'package:flutter/material.dart';
import '../theme/category_style.dart';

export '../theme/category_style.dart';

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

/// A category's icon in the category's colour (for the theme's brightness), as used on chips and in lists. The label
/// is always shown next to it, so colour is never the only cue.
class CategoryIcon extends StatelessWidget {
  final String category;
  final double size;
  const CategoryIcon(this.category, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => Icon(categoryIcon(category), size: size, color: categoryColorOf(context, category));
}

/// Round, lightly tinted avatar with the category's icon, at the start of a list row.
class CategoryAvatar extends StatelessWidget {
  final String category;
  const CategoryAvatar(this.category, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = categoryColorOf(context, category);
    return ExcludeSemantics(
      child: CircleAvatar(backgroundColor: c.withValues(alpha: 0.15), child: Icon(categoryIcon(category), color: c)),
    );
  }
}
