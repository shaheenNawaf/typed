import 'dart:math' as math;

import '../habits/habit.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_words.dart' show unbroken;
import '../models/note.dart';
import '../utils/markdown_display.dart';
import '../utils/note_kind.dart';
import '../utils/note_storage.dart';

/// A habit's last week.
class HabitWeek {
  final Habit habit;

  /// Monday first: true done, false missed, null when nothing was asked.
  final List<bool?> days;

  const HabitWeek(this.habit, this.days);

  int get done => days.where((d) => d == true).length;
  bool get isFull =>
      done > 1 && !habit.isWeekly && !days.contains(false);
}

/// Monday's look back at last week: what got done, what was written, and
/// where the money went — a fresh-start moment, never a scorecard. Every
/// list is the seven days, Monday first.
class WeekRecap {
  /// Monday of last week.
  final DateTime start;

  final List<int> tasksByDay;

  /// Pages written and voice memos kept.
  final List<int> notesByDay;
  final List<HabitWeek> habits;

  /// Spent each day, Monday first, in [currency].
  final List<int> spentByDay;
  final String currency;

  const WeekRecap({
    required this.start,
    required this.tasksByDay,
    required this.notesByDay,
    required this.habits,
    required this.spentByDay,
    required this.currency,
  });

  DateTime get end => start.add(const Duration(days: 6));
  int get spent => _sum(spentByDay);
  int get tasks => _sum(tasksByDay);
  int get notes => _sum(notesByDay);
  int get habitsDone => _sum(habitsByDay);

  List<int> get habitsByDay => [
    for (var i = 0; i < 7; i++)
      habits.where((h) => h.days[i] == true).length,
  ];

  /// Habits, tasks and notes together.
  List<int> get doneByDay => [
    for (var i = 0; i < 7; i++) habitsByDay[i] + tasksByDay[i] + notesByDay[i],
  ];

  /// Index (0 = Monday) of the largest day; null when there is none.
  static int? biggestOf(List<int> days) {
    final most = days.reduce(math.max);
    return most > 0 ? days.indexOf(most) : null;
  }

  static int _sum(List<int> days) => days.fold(0, (a, b) => a + b);

  bool get hasActivity => _sum(doneByDay) > 0 || spent > 0;
}

/// Local midnight [n] days after [d].
DateTime _dayPlus(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Last week (Monday to Sunday) as of [now]. [doneLog] maps local epoch
/// days to tasks finished that day.
WeekRecap buildWeekRecap(
  List<Note> notes,
  Map<int, int> doneLog,
  DateTime now, {
  Iterable<Habit> habits = const [],
}) {
  final today = DateTime(now.year, now.month, now.day);
  final thisMonday = _dayPlus(today, -(today.weekday - 1));
  final start = _dayPlus(thisMonday, -7);
  bool inWeek(DateTime d, DateTime from) =>
      !d.isBefore(from) && d.isBefore(_dayPlus(from, 7));

  final firstDay = localEpochDay(start);
  int dayIndex(DateTime d) =>
      (epochDayOf(d) - epochDayOf(start)).clamp(0, 6);

  final written = List.filled(7, 0);
  for (final n in notes) {
    if (n.isDeleted || isSeedNote(n) || isFinanceNote(n)) continue;
    if (!inWeek(n.createdAt, start)) continue;
    written[dayIndex(n.createdAt)]++;
  }

  // Spending per day, in the currency spent most.
  final byCurrency = <String, List<int>>{};
  for (final n in notes) {
    if (!isVisibleFinanceNote(n)) continue;
    for (final e in n.amounts) {
      if (e.isDemo || (e.type ?? n.type) != 'expense') continue;
      final cur = e.currency ?? n.currency ?? 'PHP';
      if (!inWeek(e.date, start)) continue;
      final days = byCurrency.putIfAbsent(cur, () => List.filled(7, 0));
      days[dayIndex(e.date)] += e.amount;
    }
  }
  var currency = 'PHP';
  var most = -1;
  byCurrency.forEach((cur, days) {
    final total = days.fold(0, (a, b) => a + b);
    if (total > most) {
      most = total;
      currency = cur;
    }
  });

  final monday = epochDayOf(start);
  return WeekRecap(
    start: start,
    tasksByDay: [for (var i = 0; i < 7; i++) doneLog[firstDay + i] ?? 0],
    notesByDay: written,
    habits: [
      for (final h in habits)
        HabitWeek(h, [
          for (var day = monday; day < monday + 7; day++)
            h.isDoneOn(day)
                ? true
                : h.isWeekly || !h.isScheduledOn(day)
                ? null
                : false,
        ]),
    ],
    spentByDay: byCurrency[currency] ?? List.filled(7, 0),
    currency: currency,
  );
}

/// What the habits card says: the word to light up, and the rest around it.
({String lit, String after}) habitWeekWords(List<HabitWeek> habits) {
  for (final h in habits) {
    if (!h.isFull) continue;
    final every = h.days.contains(null) ? 'every time' : 'every single day';
    return (lit: h.habit.name, after: ', ${unbroken('$every.')}');
  }
  // An x-per-week habit asked for its x.
  int asked(HabitWeek h) => h.habit.isWeekly
      ? math.max(h.habit.timesPerWeek, h.done)
      : h.days.nonNulls.length;
  final done = habits.fold(0, (n, h) => n + h.done);
  final due = habits.fold(0, (n, h) => n + asked(h));
  return (
    lit: '$done of $due',
    after: done >= due * 0.8 ? ' habits done. ${unbroken('Great week!')}' : ' habits done.',
  );
}

/// A round amount (minor units) one block stands for, so the largest day is
/// at most ten blocks tall.
int moneyBlock(int largestDay) {
  for (var size = 100; ; size *= 10) {
    for (final m in const [1, 2, 5]) {
      if (largestDay <= size * m * 10) return size * m;
    }
  }
}
