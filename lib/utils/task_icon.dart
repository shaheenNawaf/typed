import 'package:flutter/material.dart';

/// The icon in a task's capsule on Home (docs/home-redesign/final, C v5):
/// read off the task's own words, English or Taglish. First match wins, so
/// the more specific words come first. No match: a plain task mark.
IconData taskIcon(String text) {
  final t = text.toLowerCase();
  for (final (pattern, icon) in _rules) {
    if (pattern.hasMatch(t)) return icon;
  }
  return Icons.task_alt_rounded;
}

// Whole words, with a plural or -ing/-ed ending ("eggs", "calling").
RegExp _w(String words) => RegExp('\\b(?:$words)(?:s|es|ing|ed)?\\b');

final _rules = <(RegExp, IconData)>[
  (_w('meralco|electric|kuryente|power bill'), Icons.bolt_rounded),
  (_w('water bill|maynilad|manila water|tubig'), Icons.water_drop_outlined),
  (_w('internet|wifi|pldt|globe|converge|load'), Icons.wifi_rounded),
  (_w('rent|upa'), Icons.home_outlined),
  (_w('bank|deposit|withdraw|atm|gcash|maya'), Icons.account_balance_outlined),
  (_w('pay|bayad|bayaran|bill|loan|utang|tuition'), Icons.payments_outlined),
  (
    _w(
      'dentist|doctor|clinic|hospital|checkup|check-up|meds|medicine|gamot|vitamin',
    ),
    Icons.medical_services_outlined,
  ),
  (
    _w('pick up|pickup|sundo|sunduin|drop off|hatid|drive|car|grab|commute'),
    Icons.directions_car_outlined,
  ),
  (_w('flight|airport|trip|travel|book a|biyahe'), Icons.flight_outlined),
  (_w('egg|itlog'), Icons.egg_outlined),
  (
    _w('buy|bili|bilhin|grocer|palengke|market|shop|order'),
    Icons.shopping_basket_outlined,
  ),
  (
    _w('cook|luto|dinner|lunch|breakfast|almusal|hapunan|tanghalian|eat|kain'),
    Icons.restaurant_outlined,
  ),
  (_w('call|tawag|tawagan|phone'), Icons.call_outlined),
  (
    _w('text|i-text|message|reply|chat|viber|messenger'),
    Icons.chat_bubble_outline_rounded,
  ),
  (_w('email|e-mail|mail|inbox'), Icons.mail_outline_rounded),
  (
    _w('meeting|meet|standup|sync|interview|presentation'),
    Icons.groups_outlined,
  ),
  (
    _w('gym|run|jog|workout|exercise|yoga|walk|swim'),
    Icons.fitness_center_rounded,
  ),
  (
    _w('laundry|labada|wash|linis|clean|vacuum|dishes|hugas'),
    Icons.cleaning_services_outlined,
  ),
  (_w('trash|basura|bins|garbage'), Icons.delete_outline_rounded),
  (_w('plant|garden|halaman|water the'), Icons.yard_outlined),
  (
    _w('parcel|package|lbc|delivery|padala|courier'),
    Icons.inventory_2_outlined,
  ),
  (_w('birthday|bday|gift|regalo|anniversary'), Icons.cake_outlined),
  (
    _w('school|homework|assignment|class|study|exam|review'),
    Icons.school_outlined,
  ),
  (_w('read|book|libro'), Icons.menu_book_outlined),
  (_w('haircut|gupit|salon|barber'), Icons.content_cut_rounded),
  (_w('dog|cat|pet|vet|aso|pusa'), Icons.pets_rounded),
  (
    _w('report|deck|slides|draft|write|submit|deadline|work'),
    Icons.work_outline_rounded,
  ),
  (_w('say|speak|voice|record'), Icons.mic_none_rounded),
  (_w('swipe'), Icons.swipe_rounded),
  (
    _w('mama|papa|nanay|tatay|lola|lolo|ate|kuya|family|pamilya'),
    Icons.favorite_border_rounded,
  ),
];
