import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/automaticity_math.dart';
import 'package:typed/habits/goal.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_hue.dart';
import 'package:typed/habits/habit_insights.dart';
import 'package:typed/habits/habit_words.dart';

void main() {
  final today = epochDayOf(DateTime(2026, 12, 11));

  Habit make(
    HabitBook book,
    String name,
    int since, {
    Set<int> missed = const {},
    bool doneToday = false,
    HabitFrequency frequency = HabitFrequency.daily,
  }) =>
      book.create(name: name, frequency: frequency, today: today - since)
        ..days.addAll({
          for (var d = since; d > 0; d--)
            if (!missed.contains(d)) today - d: const HabitDay(),
          if (doneToday) today: const HabitDay(),
        });

  group('the month', () {
    test('an open today is not a miss, and November is its same days', () {
      final book = HabitBook();
      make(book, 'Read', 41, missed: {2});
      final m = monthSoFar(book.active, today)!;
      expect(m.percent, 90); // 9 of the 10 days before today
      // Every one of November 1 to 11.
      expect(m.words, 'of December so far.\nNovember was at 100% by now.');
    });

    test('a better month says so, a new habit has nothing to compare', () {
      final book = HabitBook();
      make(book, 'Read', 41, missed: {for (var d = 31; d < 41; d++) d});
      expect(
        monthSoFar(book.active, today)!.words,
        startsWith('of December so far.\nUp from '),
      );
      final young = HabitBook();
      make(young, 'Read', 5);
      expect(monthSoFar(young.active, today)!.words, 'of December so far.');
    });

    test('only x-per-week habits have no percentage', () {
      final book = HabitBook();
      make(book, 'Gym', 9, frequency: HabitFrequency.xPerWeek);
      expect(monthSoFar(book.active, today), isNull);
      expect(worthKnowing(book, today), isEmpty);
    });
  });

  group('worth knowing', () {
    test('a best streak still running, then one that ended', () {
      final book = HabitBook();
      final h = make(book, 'Read', 15);
      expect(
        worthKnowing(book, today).first,
        '15 day streak, your best yet. Well done!',
      );
      h.days.remove(today - 1);
      expect(
        worthKnowing(book, today).first,
        'Your best streak yet: 14 days. Well done!',
      );
    });

    test('a habit that got easier, or runs on its own', () {
      final book = HabitBook();
      final h = make(book, 'Read 10 pages', 30, missed: {1, 5, 9, 13, 17, 21});
      h.checks.addAll([
        AutomaticityCheck(today - 26, 3),
        AutomaticityCheck(today - 12, 5),
      ]);
      expect(
        worthKnowing(book, today),
        contains('Read 10 pages feels easier now. Proud of you!'),
      );
      h.checks
        ..clear()
        ..addAll([
          AutomaticityCheck(today - 16, 6),
          AutomaticityCheck(today - 2, 7),
        ]);
      expect(
        worthKnowing(book, today),
        contains('Read 10 pages comes naturally now. Amazing!'),
      );
      // Harder, or too long ago: nothing is said.
      h.checks
        ..clear()
        ..addAll([
          AutomaticityCheck(today - 16, 5),
          AutomaticityCheck(today - 2, 3),
        ]);
      expect(worthKnowing(book, today).join(), isNot(contains('easier')));
    });

    test('a comeback', () {
      final book = HabitBook();
      make(book, 'Stretch', 8, missed: {2, 3, 6}, doneToday: false);
      expect(
        worthKnowing(book, today),
        contains('Stretch is back on track. Nice comeback!'),
      );
    });

    test('never more than two, and none when there is nothing', () {
      final book = HabitBook();
      for (final n in ['A', 'B', 'C']) {
        make(book, n, 40, missed: {2}).checks.addAll([
          AutomaticityCheck(today - 16, 2),
          AutomaticityCheck(today - 2, 4),
        ]);
      }
      expect(worthKnowing(book, today), hasLength(2));
      final quiet = HabitBook();
      make(quiet, 'A', 6, missed: {1, 2, 3, 4, 5});
      expect(worthKnowing(quiet, today), isEmpty);
    });
  });

  group('names', () {
    test('short', () {
      expect(shortHabitName('Read 10 pages'), 'Read');
      expect(shortHabitName('Stretch for 5 minutes'), 'Stretch');
      expect(shortHabitName('Drink water'), 'Drink water');
      expect(shortHabitName('8 glasses'), '8 glasses');
    });

    test('what a habit already counts', () {
      final book = HabitBook();
      expect(amountInHabit(book.create(name: 'Read 10 pages')), (
        verb: 'Read',
        amount: 10,
        unit: 'pages',
      ));
      expect(
        amountInHabit(
          book.create(name: 'Drink water', target: 8, unit: 'glasses'),
        ),
        (verb: 'Drink water', amount: 8, unit: 'glasses'),
      );
      expect(amountInHabit(book.create(name: 'Gym')), isNull);
    });
  });

  group('colours', () {
    test('each new habit gets the least used, and keeps it', () {
      final book = HabitBook();
      final made = [for (var i = 0; i < 6; i++) book.create(name: '$i')];
      expect(
        [for (final h in made) h.color],
        ['violet', 'tomato', 'sky', 'lime', 'teal', 'violet'],
      );
      book.reorder([made[3].id, made[0].id]);
      final again = HabitBook.fromJson(book.toJson());
      expect(again.byId(made[3].id)!.color, 'lime');
    });

    test('a hex from before is replaced; a linked goal follows its habit', () {
      final book = HabitBook(
        habits: [
          Habit(id: 'a', name: 'A', color: '#B8E986', createdAt: 1),
          Habit(id: 'b', name: 'B', color: 'tomato', createdAt: 1),
        ],
      );
      expect(book.byId('a')!.color, 'violet');
      final goal = book.addGoal(
        Goal(id: 'g', title: 'x', habitId: 'b', createdAt: today),
      );
      expect(book.hueOfGoal(goal), HabitHue.tomato);
      // Its habit gone for good, the goal stays the colour it was.
      book
        ..delete(book.byId('b')!, nowMs: 1)
        ..sweepDeleted(2);
      expect(goal.habitId, isNull);
      expect(book.hueOfGoal(goal), HabitHue.tomato);
    });
  });

  group('goals', () {
    test('a done day adds the step, from the day the goal began', () {
      final book = HabitBook();
      final h = book.create(name: 'Read 10 pages', today: today - 5);
      book.toggle(h, today);
      final g = book.addGoal(
        Goal(
          id: 'g',
          title: 'Read 2,000 pages',
          targetValue: 2000,
          step: 10,
          habitId: h.id,
          createdAt: today,
        ),
      );
      expect(g.currentValue, 10); // today was done already
      book.toggle(h, today - 2);
      expect(g.currentValue, 10);
      book.toggle(h, today + 1);
      expect(g.currentValue, 20);
      book.toggle(h, today);
      expect(g.currentValue, 10);
    });

    test('its own due date and parts survive saving', () {
      final g = Goal.fromJson(
        Goal(
          id: 'g',
          title: 'Read 24 books',
          verb: 'Read',
          unit: 'books',
          step: 2,
          due: today + 20,
          color: 'lime',
          targetValue: 24,
          createdAt: today,
        ).toJson(),
      );
      expect(g.dueDate, DateTime(2026, 12, 31));
      expect((g.verb, g.unit, g.step, g.color), ('Read', 'books', 2, 'lime'));
    });

    test('a Trackd title is read as its parts when it holds them', () {
      Goal goal(String title) =>
          Goal(id: 'g', title: title, targetValue: 24, createdAt: today);
      expect(goalParts(goal('Read 24 books this year')), (
        verb: 'Read',
        unit: 'books',
      ));
      expect(goalParts(goal('Read 30 books')).verb, 'Read 30 books');
      expect(goalParts(goal('Get fit')), (verb: 'Get fit', unit: ''));
    });

    test('dates to choose from', () {
      expect(dueChoices(DateTime(2026, 12, 11)), [
        DateTime(2026, 12, 31),
        DateTime(2027, 3, 31),
        DateTime(2027, 6, 30),
      ]);
      // Too near is left out, and a year end is always there.
      expect(dueChoices(DateTime(2026, 12, 28)), [
        DateTime(2027, 3, 31),
        DateTime(2027, 6, 30),
        DateTime(2027, 9, 30),
        DateTime(2027, 12, 31),
      ]);
      expect(
        dueWords(DateTime(2027, 12, 31), DateTime(2026, 12, 11)),
        'Dec 31, 2027',
      );
      expect(dueWords(DateTime(2027, 6, 30), DateTime(2026, 12, 11)), 'Jun 30');
      expect(grouped(1234567), '1,234,567');
      expect(grouped(900), '900');
    });
  });
}
