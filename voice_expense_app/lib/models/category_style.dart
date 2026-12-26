import 'package:flutter/material.dart';

/// A category's icon and colour, the same on every screen. The AI names
/// categories freely, so they are matched by keyword.
class CategoryStyle {
  final IconData icon;
  final Color color;
  const CategoryStyle(this.icon, this.color);

  static const _other = CategoryStyle(
    Icons.receipt_long_rounded,
    Color(0xFF7A7C99),
  );

  static const _styles = <(List<String>, CategoryStyle)>[
    (
      ['grocer'],
      CategoryStyle(Icons.shopping_basket_rounded, Color(0xFF5E9B2B)),
    ),
    (
      ['food', 'dining', 'coffee', 'restaurant', 'drink', 'snack'],
      CategoryStyle(Icons.restaurant_rounded, Color(0xFFE8622C)),
    ),
    (
      ['travel', 'flight', 'hotel', 'trip'],
      CategoryStyle(Icons.luggage_rounded, Color(0xFF0E93A6)),
    ),
    (
      ['transport', 'fuel', 'petrol', 'cab', 'taxi', 'uber', 'commute'],
      CategoryStyle(Icons.directions_bus_rounded, Color(0xFF2F72DE)),
    ),
    (
      ['shop', 'cloth', 'electronics'],
      CategoryStyle(Icons.shopping_bag_rounded, Color(0xFFD13C8A)),
    ),
    (
      ['entertain', 'movie', 'game', 'subscription'],
      CategoryStyle(Icons.local_activity_rounded, Color(0xFF8A4FD8)),
    ),
    (
      ['bill', 'utilit', 'electric', 'rent', 'recharge', 'internet'],
      CategoryStyle(Icons.bolt_rounded, Color(0xFFB57A00)),
    ),
    (
      ['health', 'medic', 'doctor', 'fitness'],
      CategoryStyle(Icons.favorite_rounded, Color(0xFFD8405A)),
    ),
    (
      ['educat', 'book', 'station', 'course'],
      CategoryStyle(Icons.menu_book_rounded, Color(0xFF4B5BD4)),
    ),
    (
      ['salary', 'income', 'wage', 'freelance'],
      CategoryStyle(Icons.payments_rounded, Color(0xFF12925F)),
    ),
    (
      ['refund', 'cashback'],
      CategoryStyle(Icons.replay_rounded, Color(0xFF12925F)),
    ),
    (
      ['contribution', 'share', 'gift'],
      CategoryStyle(Icons.group_rounded, Color(0xFF12925F)),
    ),
  ];

  static CategoryStyle of(String? category) {
    final name = category?.toLowerCase() ?? '';
    for (final (keywords, style) in _styles) {
      if (keywords.any(name.contains)) return style;
    }
    return _other;
  }

  /// Offered when typing an entry by hand.
  static const suggestions = [
    'Food',
    'Groceries',
    'Transport',
    'Shopping',
    'Bills',
    'Health',
    'Entertainment',
    'Travel',
    'Education',
  ];
}

IconData accountIcon(String type) => switch (type.toLowerCase()) {
  'bank' => Icons.account_balance_rounded,
  'cash' => Icons.payments_rounded,
  'credit' => Icons.credit_card_rounded,
  _ => Icons.account_balance_wallet_rounded,
};

Color accountColor(String type) => switch (type.toLowerCase()) {
  'bank' => const Color(0xFF2F72DE),
  'cash' => const Color(0xFF12925F),
  'credit' => const Color(0xFFD13C8A),
  _ => const Color(0xFF8A4FD8),
};
