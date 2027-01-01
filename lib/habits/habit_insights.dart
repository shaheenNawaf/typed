import '../utils/date_format.dart';
import 'habit.dart';
import 'habit_book.dart';
import 'habit_dates.dart';
import 'recovery_math.dart';

/// Looking back over every habit at once. No widgets, so the numbers and the
/// wording are tested on their own.

/// What one day asked for and got, over [habits]. An x-per-week habit has no
/// set day, so it never counts as asked for.
({int done, int due}) dayShare(Iterable<Habit> habits, int day) {
  var done = 0, due = 0;
  for (final h in habits) {
    if (h.isWeekly) continue;
    if (h.isDoneOn(day)) {
      done++;
      due++;
    } else if (h.isScheduledOn(day)) {
      due++;
    }
  }
  return (done: done, due: due);
}

/// Days from [from] to [to] together. An open [today] isn't a miss yet, so
/// only what is done counts on it.
({int done, int due}) spanShare(
  Iterable<Habit> habits,
  int from,
  int to,
  int today,
) {
  var done = 0, due = 0;
  for (var day = from; day <= to; day++) {
    final s = dayShare(habits, day);
    done += s.done;
    due += day == today ? s.done : s.due;
  }
  return (done: done, due: due);
}

/// This month so far, and the line beside it. Null before the month has
/// anything to count.
({int percent, String words})? monthSoFar(Iterable<Habit> habits, int today) {
  final now = dateOfEpochDay(today);
  final first = epochDayOf(DateTime(now.year, now.month));
  final s = spanShare(habits, first, today, today);
  if (s.due == 0) return null;
  final percent = (100 * s.done / s.due).round();
  final of = 'of ${monthName(now.month)} so far.';

  // The same days of the month before, when it has enough of them.
  final before = DateTime(now.year, now.month - 1);
  final length = DateTime(now.year, now.month, 0).day;
  final last = now.day < length ? now.day : length;
  final from = epochDayOf(before);
  final p = spanShare(habits, from, from + last - 1, today);
  if (p.due < 5) return (percent: percent, words: of);
  final was = (100 * p.done / p.due).round();
  final name = monthName(before.month);
  final diff = percent - was;
  return (
    percent: percent,
    words: switch (diff) {
      > 3 => '$of\nUp from $was% at this point in $name.',
      < -3 => '$of\n$name was at $was% by now.',
      _ => '$of\nAbout the same as $name.',
    },
  );
}

/// Runs of days with everything done; days that asked for nothing neither
/// add nor break.
({int current, int best, int bestEnd}) fullDayRuns(
  Iterable<Habit> habits,
  int today,
) {
  final dated = habits.where((h) => !h.isWeekly).toList();
  if (dated.isEmpty) return (current: 0, best: 0, bestEnd: 0);
  final first = dated.map((h) => h.createdAt).reduce((a, b) => a < b ? a : b);
  var run = 0, best = 0, bestEnd = 0;
  for (var day = first; day <= today; day++) {
    final s = dayShare(dated, day);
    if (s.due == 0) continue;
    if (s.done == s.due) {
      run++;
      // The later of two equal runs: that is the one still fresh.
      if (run >= best) {
        best = run;
        bestEnd = day;
      }
    } else if (day < today) {
      run = 0;
    }
  }
  return (current: run, best: best, bestEnd: bestEnd);
}

/// Up to two short, warm lines about what went well lately. Only ever what
/// is true, and nothing at all when there is nothing to celebrate.
List<String> worthKnowing(HabitBook book, int today) {
  final habits = book.active;
  final news = <String>[];

  final runs = fullDayRuns(habits, today);
  final bestIsNow = runs.current == runs.best;
  if (runs.best >= 5 && (bestIsNow || today - runs.bestEnd <= 30)) {
    news.add(
      bestIsNow
          ? '${runs.best} day streak, your best yet. Well done!'
          : 'Your best streak yet: ${runs.best} days. Well done!',
    );
  }

  for (final h in habits) {
    final checks = [...h.checks]
      ..sort((a, b) => a.epochDay.compareTo(b.epochDay));
    if (checks.length < 2 || today - checks.last.epochDay > 21) continue;
    if (h.isAutomatic) {
      news.add('${h.name} comes naturally now. Amazing!');
    } else if (checks.last.score > checks[checks.length - 2].score) {
      news.add('${h.name} feels easier now. Proud of you!');
    }
  }

  for (final h in habits.where((h) => !h.isWeekly)) {
    final done = h.doneDays;
    for (var day = today; day > today - 3; day--) {
      if (!done.contains(day)) continue;
      if (RecoveryMath.isComeback(done, day, h.isScheduledOn)) {
        news.add('${h.name} is back on track. Nice comeback!');
      }
    }
  }

  if (_bestMonth(habits, today)) {
    news.add('Your best month so far. Keep it going!');
  }

  // One habit's own run, unless the run of everything already says it.
  if (!(bestIsNow && runs.best >= 5)) {
    Habit? longest;
    for (final h in habits.where((h) => !h.isWeekly)) {
      if (h.streak(today) < 7) continue;
      if (longest == null || h.streak(today) > longest.streak(today)) {
        longest = h;
      }
    }
    if (longest != null) {
      news.add(
        '${longest.name}, ${longest.streak(today)} days straight. Love that!',
      );
    }
  }
  return news.take(2).toList();
}

bool _bestMonth(List<Habit> habits, int today) {
  final now = dateOfEpochDay(today);
  if (now.day < 10 || habits.isEmpty) return false;
  final here = spanShare(
    habits,
    epochDayOf(DateTime(now.year, now.month)),
    today,
    today,
  );
  if (here.due < 10) return false;
  final began = dateOfEpochDay(
    habits.map((h) => h.createdAt).reduce((a, b) => a < b ? a : b),
  );
  var compared = false;
  for (
    var m = DateTime(now.year, now.month - 1);
    !m.isBefore(DateTime(began.year, began.month));
    m = DateTime(m.year, m.month - 1)
  ) {
    final s = spanShare(
      habits,
      epochDayOf(m),
      epochDayOf(DateTime(m.year, m.month + 1, 0)),
      today,
    );
    if (s.due < 10) continue;
    compared = true;
    if (here.done * s.due <= s.done * here.due) return false;
  }
  return compared;
}

/// A habit's name cut to what tells it apart: "Read 10 pages" is "Read",
/// "Stretch for 5 minutes" is "Stretch".
String shortHabitName(String name) {
  final cut = RegExp(r'\s+(?:\d|for\b|at\b|before\b|after\b)').firstMatch(name);
  return cut == null || cut.start == 0 ? name : name.substring(0, cut.start);
}

/// What a habit's name already says about an amount: "Read 10 pages" is
/// (Read, 10, pages); a counted habit knows its own.
({String verb, int amount, String unit})? amountInHabit(Habit habit) {
  if (habit.isCounted) {
    return (
      verb: shortHabitName(habit.name),
      amount: habit.goal,
      unit: habit.unit.trim(),
    );
  }
  final m = RegExp(
    r'^(.+?)\s+(?:for\s+)?(\d{1,5})\s+(\p{L}+)$',
    unicode: true,
  ).firstMatch(habit.name.trim());
  return m == null
      ? null
      : (verb: m[1]!, amount: int.parse(m[2]!), unit: m[3]!);
}
