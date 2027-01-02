// Ported one-to-one from Trackd's RecoveryMathTest.kt.
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/recovery_math.dart';
import 'package:typed/habits/streak_math.dart';

int octDay(int d) => epochDayOf(DateTime(2026, 10, d));
Set<int> oct(List<int> d) => {for (final x in d) octDay(x)};

void main() {
  // Friday, October 23 2026.
  final friday = DateTime(2026, 10, 23);
  final today = epochDayOf(friday);
  int back(int n) => today - n;
  Set<int> daysBack(List<int> n) => {for (final x in n) back(x)};
  bool everyDay(int _) => true;
  bool weekdays(int d) => dateOfEpochDay(d).weekday <= 5;

  tearDown(() => WeekStart.firstDay = DateTime.monday);

  group('repair', () {
    test(
      'a single miss made up by the next two days is repaired and the run carries on',
      () {
        final done = daysBack([0, 1, 2, 4, 5, 6]);
        expect(RecoveryMath.repairedDays(done, today, everyDay), {back(3)});
        expect(RecoveryMath.runStreak(done, today, everyDay), 6);
        expect(StreakMath.habitStreak(done, today, everyDay), 3);
      },
    );

    test('two misses in a row are never repaired', () {
      final done = daysBack([0, 1, 2, 5, 6]);
      expect(RecoveryMath.repairedDays(done, today, everyDay), isEmpty);
      expect(RecoveryMath.runStreak(done, today, everyDay), 3);
    });

    test(
      "a repair needs both following days, and an open today isn't one of them yet",
      () {
        final done = daysBack([1, 3, 4, 5]);
        expect(RecoveryMath.repairedDays(done, today, everyDay), isEmpty);
        expect(
          RecoveryMath.pendingRepair(done, today, everyDay),
          PendingRepair(back(2), doneSince: 1, runBefore: 3),
        );
      },
    );

    test('only one repair in any seven days', () {
      final done = daysBack([0, 1, 3, 4, 6, 7, 8]);
      expect(RecoveryMath.repairedDays(done, today, everyDay), {back(5)});
    });

    test('best run counts through a repaired day', () {
      final done = daysBack([10, 11, 12, 14, 15]);
      expect(RecoveryMath.bestRun(done, today, everyDay), 5);
      expect(StreakMath.longestRun(done, today, everyDay), 3);
    });

    test("yesterday's miss is pending with two days needed", () {
      final pending = RecoveryMath.pendingRepair(
        daysBack([2, 3, 4, 5]),
        today,
        everyDay,
      );
      expect(pending, PendingRepair(back(1), doneSince: 0, runBefore: 4));
      expect(pending?.needed, 2);
    });

    test('a short run has nothing to repair', () {
      expect(
        RecoveryMath.pendingRepair(daysBack([1, 3, 4]), today, everyDay),
        isNull,
      );
    });

    test('nothing is pending once the repair is complete', () {
      expect(
        RecoveryMath.pendingRepair(daysBack([0, 1, 3, 4, 5]), today, everyDay),
        isNull,
      );
    });

    test('the check-in that finishes a repair says which day it repaired', () {
      final done = daysBack([0, 1, 3, 4, 5]);
      expect(RecoveryMath.repairCompletedOn(done, today, everyDay), back(2));
      expect(
        RecoveryMath.repairCompletedOn(
          done.difference({today}),
          back(1),
          everyDay,
        ),
        isNull,
      );
    });

    test("rest days don't count as misses for repair", () {
      final done = oct([12, 13, 14, 16, 19]);
      expect(RecoveryMath.repairedDays(done, today, weekdays), oct([15]));
    });
  });

  group('comebacks', () {
    test('every return after a miss is a comeback', () {
      final done = daysBack([10, 9, 6, 4, 3]);
      expect(
        RecoveryMath.comebackDays(done, today, everyDay),
        daysBack([6, 4]),
      );
      expect(RecoveryMath.isComeback(done, back(6), everyDay), isTrue);
      expect(RecoveryMath.isComeback(done, back(3), everyDay), isFalse);
    });

    test('the first check-in ever is not a comeback', () {
      expect(RecoveryMath.isComeback(daysBack([0]), today, everyDay), isFalse);
      expect(
        RecoveryMath.comebackDays(daysBack([0]), today, everyDay),
        isEmpty,
      );
    });

    test('a weekend off is not a miss for a weekdays habit', () {
      expect(
        RecoveryMath.isComeback(
          oct([12, 13, 14, 15, 16, 19]),
          octDay(19),
          weekdays,
        ),
        isFalse,
      );
      expect(
        RecoveryMath.isComeback(
          oct([12, 13, 14, 15, 19]),
          octDay(19),
          weekdays,
        ),
        isTrue,
      );
    });

    test(
      'a weekly habit comes back with the first check-in after a short week',
      () {
        final done = oct([5, 6, 7, 13, 20, 21]);
        expect(RecoveryMath.weekComebackDays(done, today, 3), oct([20]));
        expect(RecoveryMath.isWeekComeback(done, octDay(20), 3), isTrue);
        expect(RecoveryMath.isWeekComeback(done, octDay(21), 3), isFalse);
        expect(RecoveryMath.isWeekComeback(done, octDay(13), 3), isFalse);
      },
    );
  });

  group('fresh starts', () {
    test('missed days in a row since the last check-in make a lapse', () {
      expect(
        RecoveryMath.lapseLength(daysBack([5, 6]), {}, today, everyDay),
        4,
      );
    });

    test('a planned rest, a check-in today or no record means no lapse', () {
      expect(
        RecoveryMath.lapseLength(
          daysBack([5, 6]),
          daysBack([1]),
          today,
          everyDay,
        ),
        0,
      );
      expect(
        RecoveryMath.lapseLength(daysBack([0, 5, 6]), {}, today, everyDay),
        0,
      );
      expect(RecoveryMath.lapseLength({}, {}, today, everyDay), 0);
    });

    test('an older rest day stops the count but keeps the misses after it', () {
      expect(
        RecoveryMath.lapseLength(daysBack([6]), daysBack([3]), today, everyDay),
        2,
      );
    });

    test('the next fresh start is the nearer of next week and next month', () {
      expect(
        RecoveryMath.nextFreshStart(friday, firstDay: DateTime.monday),
        DateTime(2026, 10, 26),
      );
      expect(
        RecoveryMath.nextFreshStart(friday, firstDay: DateTime.sunday),
        DateTime(2026, 10, 25),
      );
      expect(
        RecoveryMath.nextFreshStart(DateTime(2026, 10, 30), firstDay: DateTime.monday),
        DateTime(2026, 11, 1),
      );
      expect(
        RecoveryMath.isFreshStart(DateTime(2026, 11, 1), firstDay: DateTime.monday),
        isTrue,
      );
      expect(
        RecoveryMath.isFreshStart(DateTime(2026, 10, 26), firstDay: DateTime.monday),
        isTrue,
      );
      expect(RecoveryMath.isFreshStart(friday, firstDay: DateTime.monday), isFalse);
    });
  });
}
