import 'habit_dates.dart';

typedef DayTest = bool Function(int epochDay);

bool _always(int _) => true;

/// Pure streak maths, ported from Trackd. Check-ins are epoch days.
abstract final class StreakMath {
  /// Bounds the walk so a degenerate schedule (pick days with no days) can't
  /// loop forever.
  static const _maxWalkDays = 366 * 10;

  /// Consecutive *scheduled* days satisfied, ending today or yesterday. Rest
  /// days are transparent: they neither extend nor break the run. If today
  /// is scheduled but unchecked, the streak counts back from yesterday, so it
  /// doesn't read zero every morning.
  static int habitStreak(
    Set<int> checkins,
    int today, [
    DayTest isScheduledOn = _always,
  ]) {
    var day = today;
    if (!checkins.contains(day) && isScheduledOn(day)) day--;
    var streak = 0;
    var walked = 0;
    while (walked++ < _maxWalkDays) {
      if (!isScheduledOn(day)) {
        day--;
        continue;
      }
      if (!checkins.contains(day)) break;
      streak++;
      day--;
    }
    return streak;
  }

  /// Streak for "X per week" habits, in satisfied weeks. The current week
  /// counts once it has enough check-ins; until then the run ends last week.
  static int weekRunStreak(Set<int> checkins, int today, int timesPerWeek) {
    var weekStart = WeekStart.ofEpoch(today);
    if (_checkedInWeek(checkins, weekStart) < timesPerWeek) weekStart -= 7;
    var weeks = 0;
    while (weekStart >= 0 &&
        _checkedInWeek(checkins, weekStart) >= timesPerWeek) {
      weeks++;
      weekStart -= 7;
    }
    return weeks;
  }

  /// Longest run of satisfied weeks for an x-per-week habit, from [since] up
  /// to this week. The current week can still be closed, so it never breaks
  /// a run.
  static int longestWeekRun(
    Set<int> checkins,
    int today,
    int timesPerWeek,
    int since,
  ) {
    if (checkins.isEmpty) return 0;
    final first = checkins.reduce((a, b) => a < b ? a : b);
    var week = WeekStart.ofEpoch(since < first ? since : first);
    final last = WeekStart.ofEpoch(today);
    var run = 0;
    var best = 0;
    while (week <= last) {
      if (_checkedInWeek(checkins, week) >= timesPerWeek) {
        run++;
        if (run > best) best = run;
      } else if (week != last) {
        run = 0;
      }
      week += 7;
    }
    return best;
  }

  static int _checkedInWeek(Set<int> checkins, int weekStart) {
    var count = 0;
    for (var offset = 0; offset < 7; offset++) {
      if (checkins.contains(weekStart + offset)) count++;
    }
    return count;
  }

  /// Check-ins inside the week starting at [weekStart].
  static int weekCheckinCount(Set<int> checkins, int weekStart) =>
      _checkedInWeek(checkins, weekStart);

  /// Longest run of satisfied scheduled days, rest days transparent.
  static int longestRun(Set<int> checkins, int today, DayTest isScheduledOn) {
    if (checkins.isEmpty) return 0;
    var longest = 0;
    var run = 0;
    var day = checkins.reduce((a, b) => a < b ? a : b);
    final maxDay = checkins.reduce((a, b) => a > b ? a : b);
    final last = today < maxDay ? today : maxDay;
    while (day <= last) {
      if (isScheduledOn(day)) {
        run = checkins.contains(day) ? run + 1 : 0;
        if (run > longest) longest = run;
      }
      day++;
    }
    return longest;
  }

  /// Current and all-time longest run of active days, where any checked
  /// habit makes a day active. Days where everything due was skipped are
  /// [restDays].
  static (int current, int longest) overallStreaks(
    Set<int> activeDays,
    int today, {
    Set<int> restDays = const {},
  }) {
    bool due(int d) => !restDays.contains(d);
    return (
      habitStreak(activeDays, today, due),
      longestRun(activeDays, today, due),
    );
  }
}
