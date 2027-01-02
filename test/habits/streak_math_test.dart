// Ported one-to-one from Trackd's StreakMathTest.kt.
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/streak_math.dart';

int oct(int d) => epochDayOf(DateTime(2026, 10, d));

void main() {
  // Friday, October 23 2026.
  final friday = oct(23);
  Set<int> daysBack(List<int> n) => {for (final x in n) friday - x};
  bool everyDay(int _) => true;
  bool weekdays(int d) => dateOfEpochDay(d).weekday <= 5;

  tearDown(() => WeekStart.firstDay = DateTime.monday);

  test('daily streak counts back through today', () {
    expect(
      StreakMath.habitStreak(daysBack([0, 1, 2, 3, 4]), friday, everyDay),
      5,
    );
  });

  test("an unchecked today doesn't zero the streak in the morning", () {
    expect(StreakMath.habitStreak(daysBack([1, 2, 3, 4]), friday, everyDay), 4);
  });

  test('a missed day ends the run', () {
    expect(
      StreakMath.habitStreak(daysBack([0, 1, 3, 4, 5]), friday, everyDay),
      2,
    );
  });

  test('rest days neither extend nor break a weekdays streak', () {
    // Mon 12 – Fri 16, then Mon 19 – Thu 22 done; Friday 23 still open.
    final done = {
      for (var d = 12; d <= 16; d++) oct(d),
      for (var d = 19; d <= 22; d++) oct(d),
    };
    expect(StreakMath.habitStreak(done, friday, weekdays), 9);
  });

  test('nothing checked is a zero streak', () {
    expect(StreakMath.habitStreak({}, friday, everyDay), 0);
  });

  test(
    'times-a-week streak counts satisfied weeks and waits on the current one',
    () {
      final done = {
        for (final d in [5, 7, 9, 12, 13, 15, 20]) oct(d),
      };
      expect(StreakMath.weekRunStreak(done, friday, 3), 2);
    },
  );

  test("times-a-week streak includes the current week once it's met", () {
    final done = {
      for (final d in [12, 13, 15, 19, 20, 21]) oct(d),
    };
    expect(StreakMath.weekRunStreak(done, friday, 3), 2);
  });

  test('week streaks follow a Sunday week start', () {
    WeekStart.firstDay = DateTime.sunday;
    final done = {
      for (final d in [11, 12, 13, 18, 19, 20]) oct(d),
    };
    expect(StreakMath.weekRunStreak(done, friday, 3), 2);
  });

  test('longest run skips rest days and stops at gaps', () {
    expect(
      StreakMath.longestRun(daysBack([10, 9, 8, 7, 5, 4]), friday, everyDay),
      4,
    );
  });

  test('longest week run ignores an unfinished current week', () {
    final done = {
      for (final d in [5, 6, 12, 13, 19]) oct(d),
    };
    expect(StreakMath.longestWeekRun(done, friday, 2, oct(5)), 2);
  });

  test(
    'overall streak counts any active day and remembers the longest run',
    () {
      final (current, longest) = StreakMath.overallStreaks(
        daysBack([0, 1, 2, 6, 7, 8, 9, 10]),
        friday,
      );
      expect(current, 3);
      expect(longest, 5);
    },
  );

  test('week start is Monday or Sunday as set', () {
    final sunday = DateTime(2026, 10, 25);
    expect(WeekStart.of(sunday, firstDay: DateTime.monday), DateTime(2026, 10, 19));
    expect(WeekStart.of(sunday, firstDay: DateTime.sunday), sunday);
    expect(WeekStart.daysLeft(DateTime(2026, 10, 19), firstDay: DateTime.monday), 7);
    expect(WeekStart.daysLeft(sunday, firstDay: DateTime.monday), 1);
    expect(WeekStart.orderedDays(firstDay: DateTime.sunday).first, DateTime.sunday);
  });

  test('a skipped day is a rest day, so the run carries on', () {
    final skipped = {oct(22)};
    final done = {
      for (final d in [19, 20, 21, 23]) oct(d),
    };
    expect(
      StreakMath.habitStreak(done, friday, (d) => !skipped.contains(d)),
      4,
    );
    expect(StreakMath.habitStreak(done, friday, everyDay), 1);
  });

  test("a day with only skips doesn't break the overall run", () {
    final (current, _) = StreakMath.overallStreaks(
      daysBack([0, 2, 3]),
      friday,
      restDays: daysBack([1]),
    );
    expect(current, 3);
  });

  test('epoch days match Trackd and survive DST', () {
    expect(epochDayOf(DateTime(1970, 1, 1)), 0);
    expect(epochDayOf(DateTime(2026, 12, 18)), 20805);
    expect(dateOfEpochDay(20805), DateTime(2026, 12, 18));
    // A day walk across the European and US DST changes stays one day apart.
    for (final d in [
      DateTime(2026, 3, 8),
      DateTime(2026, 3, 29),
      DateTime(2026, 11, 1),
    ]) {
      final e = epochDayOf(d);
      expect(dateOfEpochDay(e + 1), DateTime(d.year, d.month, d.day + 1));
    }
  });
}
