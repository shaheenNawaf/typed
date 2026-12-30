// Ported from Trackd's AutomaticityMathTest.kt and GoalAndIconTest.kt (the
// goal half; drawn icons come with the habit screens).
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/automaticity_math.dart';
import 'package:typed/habits/goal.dart';
import 'package:typed/habits/habit_dates.dart';

void main() {
  group('automaticity', () {
    const today = 20805; // Fri 18 Dec 2026
    AutomaticityCheck check(int daysAgo, int score) =>
        AutomaticityCheck(today - daysAgo, score);

    test('not automatic with fewer than two answers', () {
      expect(AutomaticityMath.isAutomatic([]), isFalse);
      expect(AutomaticityMath.isAutomatic([check(0, 7)]), isFalse);
    });

    test('two high answers in a row make it automatic', () {
      expect(
        AutomaticityMath.isAutomatic([check(28, 3), check(14, 6), check(0, 7)]),
        isTrue,
      );
    });

    test('a low latest answer undoes it, whatever came before', () {
      expect(
        AutomaticityMath.isAutomatic([check(28, 7), check(14, 7), check(0, 4)]),
        isFalse,
      );
    });

    test('answers are read in date order, not list order', () {
      expect(
        AutomaticityMath.isAutomatic([check(0, 6), check(28, 2), check(14, 7)]),
        isTrue,
      );
    });

    test('no question before two weeks of practice', () {
      expect(AutomaticityMath.isCheckDue(null, [], today), isFalse);
      expect(AutomaticityMath.isCheckDue(today - 13, [], today), isFalse);
      expect(AutomaticityMath.isCheckDue(today - 14, [], today), isTrue);
    });

    test('question returns every two weeks while forming', () {
      const start = today - 60;
      expect(
        AutomaticityMath.isCheckDue(start, [check(13, 4)], today),
        isFalse,
      );
      expect(AutomaticityMath.isCheckDue(start, [check(14, 4)], today), isTrue);
    });

    test('question spaces out to four weeks once automatic', () {
      const start = today - 90;
      final auto = [check(34, 6), check(20, 7)];
      expect(AutomaticityMath.isCheckDue(start, auto, today), isFalse);
      expect(AutomaticityMath.isCheckDue(start, auto, today + 8), isTrue);
    });

    test(
      'reminders fade when automatic and come back after two missed days',
      () {
        final auto = [check(14, 6), check(0, 6)];
        expect(AutomaticityMath.remindersFaded(auto, 0), isTrue);
        expect(AutomaticityMath.remindersFaded(auto, 1), isTrue);
        expect(AutomaticityMath.remindersFaded(auto, 2), isFalse);
        expect(AutomaticityMath.remindersFaded([check(0, 7)], 0), isFalse);
      },
    );

    test('arc counts from the first check-in and stops at 90', () {
      expect(AutomaticityMath.arcDay(null, today), 0);
      expect(AutomaticityMath.arcDay(today, today), 1);
      expect(AutomaticityMath.arcDay(today - 65, today), 66);
      expect(AutomaticityMath.arcDay(today - 200, today), 90);
    });
  });

  group('goals', () {
    Goal goal(
      TimeHorizon horizon,
      DateTime start, {
      double current = 0,
      double target = 24,
      GoalTracking tracking = GoalTracking.metric,
    }) => Goal(
      id: 'g',
      title: 'Read 24 books',
      horizon: horizon,
      tracking: tracking,
      targetValue: target,
      currentValue: current,
      createdAt: epochDayOf(start),
    );

    test('a quarter goal is due when its quarter ends', () {
      expect(
        goal(TimeHorizon.quarterly, DateTime(2026, 10, 1)).dueDate,
        DateTime(2026, 12, 31),
      );
      expect(
        goal(TimeHorizon.quarterly, DateTime(2026, 2, 14)).dueDate,
        DateTime(2026, 3, 31),
      );
    });

    test('year and multi-year goals', () {
      expect(
        goal(TimeHorizon.yearly, DateTime(2026, 5, 2)).dueDate,
        DateTime(2026, 12, 31),
      );
      expect(
        goal(TimeHorizon.twoYear, DateTime(2026, 5, 2)).dueDate,
        DateTime(2028, 5, 2),
      );
      expect(
        goal(TimeHorizon.threeYear, DateTime(2026, 5, 2)).dueDate,
        DateTime(2029, 5, 2),
      );
      // Like java.time: a leap day lands on Feb 28.
      expect(
        goal(TimeHorizon.twoYear, DateTime(2028, 2, 29)).dueDate,
        DateTime(2030, 2, 28),
      );
    });

    test('pace compares progress with an even line from start to due date', () {
      final yearGoal = goal(
        TimeHorizon.yearly,
        DateTime(2026, 1, 1),
        current: 15,
      );
      expect(
        yearGoal.paceDelta(DateTime(2026, 1, 1 + 182))!,
        closeTo(3.0, 0.1),
      );
      expect(yearGoal.paceDelta(DateTime(2026, 10, 23))!, closeTo(-4.5, 0.1));
    });

    test('milestone goals have no pace', () {
      expect(
        goal(
          TimeHorizon.quarterly,
          DateTime(2026, 10, 1),
          tracking: GoalTracking.milestone,
        ).paceDelta(DateTime(2026, 11, 1)),
        isNull,
      );
    });
  });
}
