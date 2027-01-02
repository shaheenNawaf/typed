/// Shared date labels. Month names were previously duplicated as local
/// const lists in home_screen, editor, entry_sheet, and note_storage.
const List<String> kMonthNamesLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> kMonthNamesShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Whether the phone shows a 24-hour clock; kept up to date by main.dart.
bool clock24 = false;

/// "2:05 PM", or "14:05" on a 24-hour clock.
String clockText(int hour, int minute) {
  final m = minute.toString().padLeft(2, '0');
  if (clock24) return '${hour.toString().padLeft(2, '0')}:$m';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:$m ${hour < 12 ? 'AM' : 'PM'}';
}

String monthName(int month) => kMonthNamesLong[month - 1];

String monthShort(int month) => kMonthNamesShort[month - 1];

const List<String> kWeekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// [DateTime.weekday] (1 = Monday) to its English name.
String weekdayName(int weekday) => kWeekdayNames[weekday - 1];

/// Human label used in forms: Sep 6, 2026.
String mediumDate(DateTime d) => '${monthShort(d.month)} ${d.day}, ${d.year}';

/// Short label used in quick-note titles: Sep 6.
String dayLabel(DateTime d) => '${monthShort(d.month)} ${d.day}';

const List<String> kWeekdayNamesShort = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// Human day label for recent-transaction rows: Today / Yesterday / weekday
/// abbreviation within the last 6 days, absolute M/D beyond (and for dates
/// further in the future than tomorrow). [now] is injectable for tests.
String relativeDayLabel(DateTime d, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff >= 2 && diff <= 6) return kWeekdayNamesShort[day.weekday - 1];
  if (diff < 0 && diff >= -6) return kWeekdayNamesShort[day.weekday - 1];
  return '${d.month}/${d.day}';
}

/// Day header for ledger day groups: "Today · Sep 28", "Yesterday · Sep 27",
/// "Wed · Sep 24". [relativeDayLabel] decides the Today/Yesterday wording;
/// every other day gets its weekday abbreviation.
String dayGroupLabel(DateTime d, {DateTime? now}) {
  final rel = relativeDayLabel(d, now: now);
  if (rel == 'Today' || rel == 'Yesterday') return '$rel · ${dayLabel(d)}';
  return '${kWeekdayNamesShort[d.weekday - 1]} · ${dayLabel(d)}';
}

/// Human name for a finance period window anchored at [now].
///
/// 'week' -> "This week", 'month' -> "September 2026", 'year' -> "2026",
/// anything else (including 'all') -> "All time". [now] is injectable so the
/// label can be asserted without waiting for a real month boundary.
String periodName(String period, {DateTime? now}) {
  final n = now ?? DateTime.now();
  switch (period) {
    case 'day':
      return 'Today';
    case 'week':
      return 'This week';
    case 'month':
      return '${monthName(n.month)} ${n.year}';
    case 'year':
      return '${n.year}';
    default:
      return 'All time';
  }
}
