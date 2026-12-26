import 'package:flutter/material.dart';

/// The icon for a money category (Finance rows, the editor ledger, the
/// voice sheet's money cards). Unknown categories get a plain circle.
IconData categoryIcon(String category) {
  switch (category.toLowerCase()) {
    case 'food':
    case 'food & drink':
    case 'dining':
    case 'restaurant':
      return Icons.restaurant_outlined;
    case 'transport':
    case 'transportation':
    case 'gas':
    case 'fuel':
      return Icons.directions_car_outlined;
    case 'shopping':
    case 'clothing':
      return Icons.shopping_bag_outlined;
    case 'bills':
    case 'utilities':
    case 'electric':
    case 'water':
      return Icons.receipt_outlined;
    case 'entertainment':
    case 'movies':
    case 'games':
      return Icons.movie_outlined;
    case 'health':
    case 'medical':
    case 'fitness':
      return Icons.health_and_safety_outlined;
    case 'education':
    case 'school':
    case 'tuition':
      return Icons.school_outlined;
    case 'salary':
    case 'work':
    case 'income':
      return Icons.work_outlined;
    case 'transfer':
      return Icons.swap_horiz_rounded;
    case 'freelance':
    case 'freelancing':
      return Icons.laptop_outlined;
    case 'investment':
    case 'stocks':
    case 'dividend':
      return Icons.trending_up_outlined;
    case 'groceries':
    case 'supermarket':
      return Icons.local_grocery_store_outlined;
    case 'rent':
    case 'housing':
    case 'mortgage':
      return Icons.home_outlined;
    case 'travel':
    case 'hotel':
    case 'vacation':
      return Icons.flight_outlined;
    case 'coffee':
    case 'cafe':
    case 'drinks':
      return Icons.coffee_outlined;
    case 'insurance':
      return Icons.shield_outlined;
    case 'subscription':
    case 'streaming':
      return Icons.subscriptions_outlined;
    case 'gift':
    case 'donation':
    case 'charity':
      return Icons.card_giftcard_outlined;
    default:
      return Icons.circle_outlined;
  }
}
