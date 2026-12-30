import 'habit_dates.dart';
import 'streak_math.dart';

/// A miss that can still be repaired: [needed] more done days win back a
/// [runBefore]-day run.
class PendingRepair {
  final int missedDay;
  final int doneSince;
  final int runBefore;

  const PendingRepair(
    this.missedDay, {
    required this.doneSince,
    required this.runBefore,
  });

  int get needed => RecoveryMath.repairDays - doneSince;

  @override
  bool operator ==(Object other) =>
      other is PendingRepair &&
      other.missedDay == missedDay &&
      other.doneSince == doneSince &&
      other.runBefore == runBefore;

  @override
  int get hashCode => Object.hash(missedDay, doneSince, runBefore);

  @override
  String toString() =>
      'PendingRepair($missedDay, doneSince: $doneSince, runBefore: $runBefore)';
}

/// What happens around a missed day: coming back, repairing the gap, and
/// starting fresh. Pure maths over check-ins, ported from Trackd.
///
/// Why these three: the day after a miss decides whether a habit survives. In
/// a 61,293-person megastudy, a small reward for returning after a missed
/// workout beat 53 other programs (Milkman et al. 2021, Nature). A broken
/// streak costs less motivation when it can be repaired (Silverman & Barasch
/// 2023, J. Consumer Research). New beginnings such as Monday or the 1st make
/// restarting easier (Dai, Milkman & Riis 2014, Management Science).
///
/// Every function takes `isScheduledOn` (the schedule with its skips) so rest
/// days stay transparent exactly as they are in [StreakMath].
abstract final class RecoveryMath {
  /// A missed day is repaired by this many done scheduled days straight after.
  static const repairDays = 2;

  /// At most one repaired day in any window this long.
  static const repairSpacingDays = 7;

  /// A run shorter than this has nothing to win back.
  static const minRunToRepair = 3;

  /// Missed scheduled days in a row before a fresh start is offered.
  static const lapseDays = 3;

  static const _maxWalkDays = 366 * 10;

  static int _min(Iterable<int> days) => days.reduce((a, b) => a < b ? a : b);

  /// Scheduled days from the first check-in through today, oldest first.
  /// Today is included only once done: an open today isn't a miss yet.
  static List<int> _scheduledDays(
    Set<int> checkins,
    int today,
    DayTest isScheduledOn,
  ) {
    if (checkins.isEmpty) return const [];
    final days = <int>[];
    final floor = today - _maxWalkDays;
    final first = _min(checkins);
    var day = first > floor ? first : floor;
    while (day <= today) {
      if (isScheduledOn(day) && (day < today || checkins.contains(day))) {
        days.add(day);
      }
      day++;
    }
    return days;
  }

  /// Missed days that count as repaired: a single miss inside a run, followed
  /// by [repairDays] done scheduled days, at most one per
  /// [repairSpacingDays]. Two misses in a row are never repaired.
  static Set<int> repairedDays(
    Set<int> checkins,
    int today,
    DayTest isScheduledOn,
  ) {
    final days = _scheduledDays(checkins, today, isScheduledOn);
    final repaired = <int>{};
    var lastRepair = -(1 << 40);
    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      if (checkins.contains(day)) continue;
      if (i == 0 || !checkins.contains(days[i - 1])) continue;
      var madeUp = true;
      for (var offset = 1; offset <= repairDays; offset++) {
        final j = i + offset;
        if (j >= days.length || !checkins.contains(days[j])) {
          madeUp = false;
          break;
        }
      }
      if (!madeUp || day - lastRepair < repairSpacingDays) continue;
      repaired.add(day);
      lastRepair = day;
    }
    return repaired;
  }

  /// The schedule with repaired days made transparent.
  static DayTest withRepairs(
    Set<int> checkins,
    int today,
    DayTest isScheduledOn,
  ) {
    final repaired = repairedDays(checkins, today, isScheduledOn);
    if (repaired.isEmpty) return isScheduledOn;
    return (day) => isScheduledOn(day) && !repaired.contains(day);
  }

  /// Current run for a day-scheduled habit, repaired days as rest days.
  static int runStreak(Set<int> checkins, int today, DayTest isScheduledOn) =>
      StreakMath.habitStreak(
        checkins,
        today,
        withRepairs(checkins, today, isScheduledOn),
      );

  /// Longest run for a day-scheduled habit, repaired days as rest days.
  static int bestRun(Set<int> checkins, int today, DayTest isScheduledOn) =>
      StreakMath.longestRun(
        checkins,
        today,
        withRepairs(checkins, today, isScheduledOn),
      );

  /// Done days whose previous scheduled day was missed.
  static Set<int> comebackDays(
    Set<int> checkins,
    int today,
    DayTest isScheduledOn,
  ) {
    final days = _scheduledDays(checkins, today, isScheduledOn);
    final result = <int>{};
    for (var i = 1; i < days.length; i++) {
      if (checkins.contains(days[i]) && !checkins.contains(days[i - 1])) {
        result.add(days[i]);
      }
    }
    return result;
  }

  /// Whether checking in on [day] was a return after a miss.
  static bool isComeback(Set<int> checkins, int day, DayTest isScheduledOn) {
    if (!checkins.contains(day)) return false;
    final first = _min(checkins);
    var previous = day - 1;
    while (previous >= first) {
      if (isScheduledOn(previous)) return !checkins.contains(previous);
      previous--;
    }
    return false;
  }

  /// Comebacks for an "X per week" habit: the first check-in of a week that
  /// follows a week short of its target, once there's an earlier record.
  static Set<int> weekComebackDays(
    Set<int> checkins,
    int today,
    int timesPerWeek,
  ) {
    if (checkins.isEmpty) return const {};
    final first = _min(checkins);
    final byWeek = <int, List<int>>{};
    for (final d in checkins) {
      if (d > today) continue;
      byWeek.putIfAbsent(WeekStart.ofEpoch(d), () => []).add(d);
    }
    final result = <int>{};
    byWeek.forEach((week, days) {
      if (first >= week) return;
      if (StreakMath.weekCheckinCount(checkins, week - 7) < timesPerWeek) {
        result.add(_min(days));
      }
    });
    return result;
  }

  /// Whether checking in on [day] was a weekly habit's return after a short
  /// week.
  static bool isWeekComeback(Set<int> checkins, int day, int timesPerWeek) {
    if (!checkins.contains(day)) return false;
    final week = WeekStart.ofEpoch(day);
    if (checkins.any((d) => d >= week && d < day)) return false;
    if (_min(checkins) >= week) return false;
    return StreakMath.weekCheckinCount(checkins, week - 7) < timesPerWeek;
  }

  /// The latest miss, if repairing it is still possible and worth it.
  static PendingRepair? pendingRepair(
    Set<int> checkins,
    int today,
    DayTest isScheduledOn,
  ) {
    final days = _scheduledDays(checkins, today, isScheduledOn);
    final i = days.lastIndexWhere((d) => !checkins.contains(d));
    if (i <= 0) return null;
    final missed = days[i];
    // Everything after the latest miss is done by construction.
    final doneSince = days.length - 1 - i;
    if (doneSince >= repairDays) return null;
    if (!checkins.contains(days[i - 1])) return null;
    final repaired = repairedDays(checkins, today, isScheduledOn);
    if (repaired.any((r) {
      final gap = missed - r;
      return gap >= 1 && gap < repairSpacingDays;
    })) {
      return null;
    }
    final runBefore = StreakMath.habitStreak(
      checkins,
      days[i - 1],
      (d) => isScheduledOn(d) && !repaired.contains(d),
    );
    if (runBefore < minRunToRepair) return null;
    return PendingRepair(missed, doneSince: doneSince, runBefore: runBefore);
  }

  /// The next [count] scheduled days still open, from today unless done.
  static List<int> upcomingDays(
    int today,
    bool todayDone,
    int count,
    DayTest isScheduledOn,
  ) {
    final days = <int>[];
    var day = todayDone ? today + 1 : today;
    while (days.length < count && day < today + 60) {
      if (isScheduledOn(day)) days.add(day);
      day++;
    }
    return days;
  }

  /// The missed day that checking in on [day] just repaired, if it did.
  static int? repairCompletedOn(
    Set<int> checkins,
    int day,
    DayTest isScheduledOn,
  ) {
    final days = _scheduledDays(checkins, day, isScheduledOn);
    for (final missed in repairedDays(checkins, day, isScheduledOn)) {
      final j = days.indexOf(missed) + repairDays;
      if (j >= 0 && j < days.length && days[j] == day) return missed;
    }
    return null;
  }

  /// Scheduled days missed in a row, counting back from yesterday. Zero when
  /// today is done, when there's no record yet, or when the latest scheduled
  /// day was a planned rest: a skip means the user already chose how to
  /// restart.
  static int lapseLength(
    Set<int> checkins,
    Set<int> skips,
    int today,
    DayTest onSchedule,
  ) {
    if (checkins.contains(today)) return 0;
    final before = checkins.where((d) => d < today);
    if (before.isEmpty) return 0;
    final first = _min(before);
    var day = today - 1;
    var missed = 0;
    while (day >= first) {
      if (checkins.contains(day)) break;
      if (onSchedule(day)) {
        if (skips.contains(day)) break;
        missed++;
      }
      day--;
    }
    return missed;
  }

  /// The nearest new beginning after [today]: the next week start or the 1st
  /// of next month.
  static DateTime nextFreshStart(DateTime today, {bool? mondayFirst}) {
    final week = WeekStart.of(today, mondayFirst: mondayFirst);
    final nextWeek = DateTime(week.year, week.month, week.day + 7);
    final nextMonth = DateTime(today.year, today.month + 1, 1);
    return nextWeek.isBefore(nextMonth) ? nextWeek : nextMonth;
  }

  /// Whether [day] is itself a new beginning: the first of a week or month.
  static bool isFreshStart(DateTime day, {bool? mondayFirst}) {
    if (day.day == 1) return true;
    final week = WeekStart.of(day, mondayFirst: mondayFirst);
    return week.year == day.year &&
        week.month == day.month &&
        week.day == day.day;
  }
}
