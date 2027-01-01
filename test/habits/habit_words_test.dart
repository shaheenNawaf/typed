import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_words.dart';
import 'package:typed/utils/task_icon.dart';

void main() {
  // Fri Dec 11 2026; its week starts Mon Dec 7.
  final fri = epochDayOf(DateTime(2026, 12, 11));
  Habit habit({
    Iterable<int> done = const [],
    HabitFrequency frequency = HabitFrequency.daily,
    int since = 60,
    String cue = '',
    int target = 1,
  }) => Habit(
    id: 'h',
    name: 'Read',
    frequency: frequency,
    cue: cue,
    target: target,
    createdAt: fri - since,
    days: {for (final d in done) fri - d: HabitDay(amount: target)},
  );

  test('a cue gets After only when it has no word of its own', () {
    expect(cuePhrase('dinner'), 'After dinner');
    expect(cuePhrase('before bed'), 'Before bed');
    expect(cuePhrase('After coffee'), 'After coffee');
    expect(cuePhrase('online class'), 'After online class');
    expect(cuePhrase('  '), '');
  });

  test('names inside a sentence', () {
    expect(lowerFirst('Read 10 pages'), 'read 10 pages');
    expect(lowerFirst('PT exercises'), 'PT exercises');
    expect(lowerFirst(''), '');
  });

  test('days and times in words', () {
    expect(frequencyWords(HabitFrequency.daily), 'every day');
    expect(
      frequencyWords(HabitFrequency.pickDays, customDays: [0, 1, 3]),
      'on Mon, Wed and Sun',
    );
    expect(frequencyWords(HabitFrequency.pickDays, customDays: [2]), 'on Tue');
    expect(
      frequencyWords(HabitFrequency.xPerWeek, timesPerWeek: 1),
      'once a week',
    );
    expect(clockWords('21:30'), '9:30 PM');
    expect(clockWords('00:05'), '12:05 AM');
    expect(clockWords('12:00'), '12:00 PM');
    expect(clockWords('25:00'), isNull);
    expect(clockWords('nine'), isNull);
  });

  test('the line under the name', () {
    expect(
      habitMeta(habit(cue: 'dinner', done: [1, 2, 3]), fri),
      'After dinner · 3 days',
    );
    expect(habitMeta(habit(done: [1]), fri), 'Every day · 1 day');
    expect(habitMeta(habit(), fri), 'Every day');
    final water = habit(target: 8, done: [1, 2]);
    water.days[fri] = const HabitDay(amount: 3);
    expect(habitMeta(water, fri), '3 of 8 today · 2 days');
    expect(
      habitMeta(
        habit(frequency: HabitFrequency.xPerWeek, done: [2, 4, 7]),
        fri,
      ),
      '3 a week · 2 so far',
    );
  });

  test('the week, day by day', () {
    const d = HabitMark.done, f = HabitMark.future, r = HabitMark.rest;
    expect(weekMarks(habit(done: [1, 2, 3, 4]), fri), [
      d, d, d, d, HabitMark.open, f, f, //
    ]);
    // Tuesday missed, made up on Wednesday and Thursday.
    expect(weekMarks(habit(done: [1, 2, 4, 5, 6]), fri)[1], HabitMark.repaired);
    expect(weekMarks(habit(done: [4, 5]), fri)[1], HabitMark.missed);
    // Began on Thursday: the days before were never asked for.
    expect(weekMarks(habit(since: 1, done: [1]), fri).take(4), [r, r, r, d]);
    // No set day, so nothing open and nothing missed.
    expect(
      weekMarks(habit(frequency: HabitFrequency.xPerWeek, done: [4]), fri),
      [d, r, r, r, r, f, f],
    );
  });

  test('the ring is the share of the week planned', () {
    expect(weekProgress(habit(done: [1, 2, 3, 4]), fri), closeTo(4 / 7, 1e-9));
    expect(
      weekProgress(
        habit(frequency: HabitFrequency.weekdays, done: [0, 1, 2, 3, 4]),
        fri,
      ),
      1,
    );
    expect(
      weekProgress(
        habit(frequency: HabitFrequency.xPerWeek, done: [0, 1, 2, 3, 4]),
        fri,
      ),
      1,
    );
  });

  test('left today counts what is due, not the weekly ones', () {
    final rested = habit()
      ..days[fri] = const HabitDay(amount: 0, skipped: true);
    expect(
      habitsLeft([
        habit(),
        habit(done: [0]),
        habit(frequency: HabitFrequency.weekends),
        habit(frequency: HabitFrequency.xPerWeek),
        rested,
      ], fri),
      1,
    );
  });

  test('icons', () {
    expect(habitIcon('Drink water'), Icons.water_drop_outlined);
    expect(habitIcon('Water the plants'), Icons.yard_outlined);
    expect(habitIcon('Read 10 pages'), Icons.menu_book_outlined);
    expect(habitIcon('Zzyzx'), Icons.loop_rounded);
    expect(taskIcon('Zzyzx'), Icons.task_alt_rounded);
  });
}
