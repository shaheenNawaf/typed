import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/home/week_recap.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/utils/note_storage.dart';

void main() {
  // Monday, Nov 9 2026: last week is Nov 2 (Mon) – Nov 8 (Sun).
  final now = DateTime(2026, 11, 9, 10);

  Note note(String id, DateTime created, {List<String> tags = const []}) =>
      Note(id: id, title: id, content: '', tags: tags, createdAt: created);

  MoneyEntry spend(int pesos, DateTime d, String cat, {bool demo = false}) =>
      MoneyEntry(
        id: '$cat${d.day}$pesos',
        amount: pesos * 100,
        category: cat,
        date: d,
        type: 'expense',
        isDemo: demo,
      );

  Note ledger(List<MoneyEntry> entries) => Note(
        id: 'fin',
        title: 'Money',
        content: '',
        tags: const [],
        type: 'expense',
        currency: 'PHP',
        amounts: entries,
        createdAt: DateTime(2026, 11, 3),
      );

  test('counts last week only', () {
    final r = buildWeekRecap([
      note('a', DateTime(2026, 11, 3, 9)),
      note('b', DateTime(2026, 11, 8, 23)),
      note('v', DateTime(2026, 11, 4), tags: const ['voice']),
      note('old', DateTime(2026, 10, 30)),
      note('now', DateTime(2026, 11, 9, 8)),
      note('x_guide', DateTime(2026, 11, 3), tags: const ['guide']),
      ledger([]),
    ], {
      localEpochDay(DateTime(2026, 11, 3)): 2,
      localEpochDay(DateTime(2026, 11, 5)): 3,
      localEpochDay(DateTime(2026, 11, 9)): 9, // this week
    }, now);
    expect(r.start, DateTime(2026, 11, 2));
    expect(r.end, DateTime(2026, 11, 8));
    // A voice memo is a note too.
    expect(r.notesByDay, [0, 1, 1, 0, 0, 0, 1]);
    expect(r.tasksByDay, [0, 2, 0, 3, 0, 0, 0]);
    expect(r.doneByDay, [0, 3, 1, 3, 0, 0, 1]);
    expect(WeekRecap.biggestOf(r.doneByDay), 1);
    expect(r.hasActivity, isTrue);
  });

  test('spending by day, and the biggest day', () {
    final r = buildWeekRecap([
      ledger([
        spend(200, DateTime(2026, 11, 2, 12), 'Transport'),
        spend(1000, DateTime(2026, 11, 5, 19), 'Food'),
        spend(300, DateTime(2026, 10, 29), 'Food'), // the week before
        spend(5000, DateTime(2026, 11, 6), 'Food', demo: true),
      ]),
    ], {}, now);
    expect(r.spentByDay, [20000, 0, 0, 100000, 0, 0, 0]);
    expect(r.spent, 120000);
    expect(WeekRecap.biggestOf(r.spentByDay), 3); // Thursday
  });

  test('a block of money is round, and ten make the tallest day', () {
    expect(moneyBlock(145000), 20000);
    expect(moneyBlock(100000), 10000);
    expect(moneyBlock(4500), 500);
    expect(moneyBlock(90), 100);
  });

  group('habits', () {
    final monday = epochDayOf(DateTime(2026, 11, 2));
    Habit habit(
      String name,
      Set<int> done, {
      HabitFrequency frequency = HabitFrequency.daily,
    }) => Habit(
      id: name,
      name: name,
      frequency: frequency,
      createdAt: monday - 20,
      days: {for (final d in done) monday + d: const HabitDay()},
    );
    List<HabitWeek> weeks(List<Habit> habits) =>
        buildWeekRecap([], {}, now, habits: habits).habits;
    String words(List<HabitWeek> h) {
      final w = habitWeekWords(h);
      return '${w.lit}${w.after}'.replaceAll('\u00A0', ' ');
    }

    test('done, missed, and days that asked for nothing', () {
      final w = weeks([
        habit('Run', {0, 1, 3}, frequency: HabitFrequency.weekdays),
      ]).single;
      expect(w.days, [true, true, false, true, false, null, null]);
      expect(w.done, 3);
      expect(buildWeekRecap([], {}, now, habits: [w.habit]).hasActivity, true);
    });

    test('the title names a full week, or says how much of it', () {
      final full = habit('Read 10 pages', {0, 1, 2, 3, 4, 5, 6});
      final most = habit('Stretch', {0, 1, 2, 3, 4, 5});
      final few = habit('Water', {1});
      expect(words(weeks([most, full])), 'Read 10 pages, every single day.');
      expect(words(weeks([most])), '6 of 7 habits done. Great week!');
      expect(words(weeks([most, few])), '7 of 14 habits done.');
      expect(
        words(
          weeks([
            habit('Run', {0, 1, 2, 3, 4}, frequency: HabitFrequency.weekdays),
          ]),
        ),
        'Run, every time.',
      );
      expect(
        words(weeks([habit('Gym', {1, 3}, frequency: HabitFrequency.xPerWeek)])),
        '2 of 3 habits done.',
      );
    });
  });

  test('a quiet week has nothing to show', () {
    expect(buildWeekRecap([], {}, now).hasActivity, isFalse);
  });
}
