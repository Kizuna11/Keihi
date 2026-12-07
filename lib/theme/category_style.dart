// Category colour system: one place mapping every category to a muted colour (light and dark variants) and an icon, with a stable fallback for custom categories.
import 'package:flutter/material.dart';

/// A category's colours in light and dark mode. Muted, and away from the yellow accent, so a category never looks
/// like the thing to tap. Every colour is at least 3:1 against the page and the cards in its mode.
@immutable
class CategoryColors {
  final Color light, dark;
  const CategoryColors(this.light, this.dark);
  Color of(Brightness b) => b == Brightness.light ? light : dark;
}

/// The built-in categories (kCategories).
const kCategoryColors = <String, CategoryColors>{
  'Food': CategoryColors(Color(0xFFB5573B), Color(0xFFE39478)), // terracotta
  'Transport': CategoryColors(Color(0xFF3F6F9E), Color(0xFF8DB3DC)), // slate blue
  'Shopping': CategoryColors(Color(0xFF8A5A83), Color(0xFFC9A0C2)), // plum
  'Entertainment': CategoryColors(Color(0xFFB04A64), Color(0xFFE68DA3)), // rose
  'Others': CategoryColors(Color(0xFF7A746C), Color(0xFFABA59C)), // warm grey
};

/// Custom and AI-suggested categories get one of these, chosen from the name (the same name always gets the same
/// colour, on every phone).
const kFallbackCategoryColors = <CategoryColors>[
  CategoryColors(Color(0xFF2F8273), Color(0xFF74C2B1)), // teal
  CategoryColors(Color(0xFF5A6396), Color(0xFFA4ACDB)), // dusk blue
  CategoryColors(Color(0xFF8A6248), Color(0xFFC9A288)), // walnut
  CategoryColors(Color(0xFF2E7C91), Color(0xFF74BFD2)), // lagoon
  CategoryColors(Color(0xFF4F7F3A), Color(0xFF9CC285)), // moss
  CategoryColors(Color(0xFFA2463F), Color(0xFFE38E86)), // brick
  CategoryColors(Color(0xFF7D5F94), Color(0xFFBCA3D2)), // heather
  CategoryColors(Color(0xFF5D7480), Color(0xFFA3B6C1)), // steel
  CategoryColors(Color(0xFF8C5E2E), Color(0xFFD6A876)), // cinnamon
  CategoryColors(Color(0xFF3D7F66), Color(0xFF86C6AA)), // jade
];

/// Index into [kFallbackCategoryColors] for [name]: a simple hash of the lower-case name, stable across runs.
int fallbackCategoryIndex(String name) =>
    name.toLowerCase().codeUnits.fold(0, (a, b) => (a * 31 + b) & 0xffffff) % kFallbackCategoryColors.length;

CategoryColors categoryColors(String name) =>
    kCategoryColors[name] ?? kFallbackCategoryColors[fallbackCategoryIndex(name)];

/// [name]'s colour in light ([b] omitted) or dark mode. Widgets use [categoryColorOf], which follows the theme.
Color categoryColor(String name, [Brightness b = Brightness.light]) => categoryColors(name).of(b);

/// [name]'s colour for the current theme's brightness.
Color categoryColorOf(BuildContext context, String name) => categoryColor(name, Theme.of(context).brightness);

// Keys are lower case so AI suggestions match whatever their capitalisation.
const kCategoryIcons = <String, IconData>{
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

/// [name]'s icon; unknown categories get a plain label icon.
IconData categoryIcon(String name) => kCategoryIcons[name.toLowerCase()] ?? Icons.label_outline;
