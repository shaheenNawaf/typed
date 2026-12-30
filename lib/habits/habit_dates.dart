/// Habits count in epoch days (days since 1970-01-01 of the local calendar
/// date), the same scheme as `localEpochDay` in note_storage.dart and
/// Trackd's `epochDay`, so a Trackd backup's days carry over unchanged.
int epochDayOf(DateTime when) =>
    DateTime.utc(when.year, when.month, when.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// The local calendar date of [epochDay], at midnight.
DateTime dateOfEpochDay(int epochDay) {
  final utc = DateTime.utc(1970, 1, 1 + epochDay);
  return DateTime(utc.year, utc.month, utc.day);
}

/// Today as an epoch day.
int todayEpochDay([DateTime? now]) => epochDayOf(now ?? DateTime.now());

/// The one place that knows where a week begins. Every week window in the
/// habits module (x-per-week targets and streaks, the week strip, insights)
/// goes through here, so a Sunday-first user never sees two different weeks.
abstract final class WeekStart {
  /// Mirrors the "Week starts on" setting.
  static bool mondayFirst = true;

  /// 0 on the first day of the week, 6 on the last.
  static int daysIntoWeek(DateTime date, {bool? mondayFirst}) =>
      (mondayFirst ?? WeekStart.mondayFirst)
      ? date.weekday - 1
      : date.weekday % 7;

  /// The first day of the week containing [date].
  static DateTime of(DateTime date, {bool? mondayFirst}) => DateTime(
    date.year,
    date.month,
    date.day - daysIntoWeek(date, mondayFirst: mondayFirst),
  );

  /// Epoch day of the first day of the week containing [epochDay].
  static int ofEpoch(int epochDay, {bool? mondayFirst}) =>
      epochDayOf(of(dateOfEpochDay(epochDay), mondayFirst: mondayFirst));

  /// Days left in the week including [date] itself: 7 on the first day.
  static int daysLeft(DateTime date, {bool? mondayFirst}) =>
      7 - daysIntoWeek(date, mondayFirst: mondayFirst);

  /// The seven weekdays in display order, as [DateTime.weekday] values.
  static List<int> orderedDays({bool? mondayFirst}) =>
      (mondayFirst ?? WeekStart.mondayFirst)
      ? const [1, 2, 3, 4, 5, 6, 7]
      : const [7, 1, 2, 3, 4, 5, 6];
}
