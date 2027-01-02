import '../utils/id.dart';
import 'automaticity_math.dart';
import 'goal.dart';
import 'habit.dart';
import 'habit_dates.dart';
import 'habit_hue.dart';
import 'recovery_math.dart';
import 'streak_math.dart';

/// Everything the habits module keeps: habits with their days, goals, and
/// notes written about a whole day. Replaces Trackd's Room tables and
/// repository; every change goes through here so linked goals, starts and
/// history stay consistent.
class HabitBook {
  final List<Habit> habits;
  final List<Goal> goals;

  /// A line about a whole day, by epoch day.
  final Map<int, String> dayNotes;

  HabitBook({
    List<Habit>? habits,
    List<Goal>? goals,
    Map<int, String>? dayNotes,
  }) : habits = habits ?? [],
       goals = goals ?? [],
       dayNotes = dayNotes ?? {} {
    giveColors();
  }

  /// Habits shown everywhere: not archived, not deleted, in sort order.
  List<Habit> get active =>
      habits.where((h) => !h.isArchived && !h.isDeleted).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  List<Habit> get archived =>
      habits.where((h) => h.isArchived && !h.isDeleted).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  Habit? byId(String id) {
    for (final h in habits) {
      if (h.id == id) return h;
    }
    return null;
  }

  // ── Colours ─────────────────────────────────────────────────────────

  /// Every habit, and every goal counted by hand, keeps one of the five
  /// colours. Ones without (from before colours, or Trackd's own hex) get
  /// the least used.
  void giveColors() {
    final ordered = [...habits]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    for (final h in ordered) {
      if (HabitHue.byName(h.color) == null) h.color = nextColor.name;
    }
    for (final g in goals) {
      if (g.habitId == null && HabitHue.byName(g.color) == null) {
        g.color = nextColor.name;
      }
    }
  }

  HabitHue get nextColor => HabitHue.next([
    for (final h in habits)
      if (!h.isDeleted) h.color,
    for (final g in goals)
      if (g.habitId == null) g.color,
  ]);

  HabitHue hueOf(Habit habit) =>
      HabitHue.byName(habit.color) ?? HabitHue.violet;

  /// A goal a habit moves has that habit's colour.
  HabitHue hueOfGoal(Goal goal) {
    final habit = goal.habitId == null ? null : byId(goal.habitId!);
    return habit == null
        ? HabitHue.byName(goal.color) ?? HabitHue.violet
        : hueOf(habit);
  }

  // ── Habits ──────────────────────────────────────────────────────────

  Habit add(Habit habit) {
    habit.sortOrder = habits.isEmpty
        ? 0
        : habits.map((h) => h.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
    if (HabitHue.byName(habit.color) == null) habit.color = nextColor.name;
    habits.add(habit);
    return habit;
  }

  /// Creates a habit starting today.
  Habit create({
    required String name,
    String icon = '',
    String color = '',
    HabitFrequency frequency = HabitFrequency.daily,
    List<int>? customDays,
    int timesPerWeek = 3,
    List<String>? remindTimes,
    bool remind = false,
    bool keepReminder = false,
    String cue = '',
    int target = 1,
    String unit = '',
    int? today,
  }) => add(
    Habit(
      id: generateId('h_'),
      name: name,
      icon: icon,
      color: color,
      frequency: frequency,
      customDays: customDays,
      timesPerWeek: timesPerWeek,
      remindTimes: remindTimes,
      remind: remind,
      keepReminder: keepReminder,
      cue: cue,
      target: target,
      unit: unit,
      createdAt: today ?? todayEpochDay(),
    ),
  );

  /// Changing how much makes a day done never rewrites history: days done
  /// under the old target stay done under the new one.
  void setTarget(Habit habit, int target) {
    final oldGoal = habit.goal;
    habit.target = target;
    final newGoal = habit.goal;
    if (oldGoal == newGoal) return;
    habit.days.updateAll(
      (_, d) =>
          !d.skipped && d.amount >= oldGoal ? d.copyWith(amount: newGoal) : d,
    );
  }

  void setArchived(Habit habit, bool archived, {int? today}) {
    habit.archivedAt = archived ? (today ?? todayEpochDay()) : 0;
  }

  /// Writes the given order as the habits' sort order.
  void reorder(List<String> orderedIds) {
    for (var i = 0; i < orderedIds.length; i++) {
      byId(orderedIds[i])?.sortOrder = i;
    }
  }

  /// Soft delete: the habit keeps its history and goal links so Undo can
  /// bring it back intact. [sweepDeleted] removes it for good later.
  void delete(Habit habit, {int? nowMs}) {
    if (habit.deletedAt == 0) {
      habit.deletedAt = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    }
  }

  void restore(Habit habit) => habit.deletedAt = 0;

  /// Removes habits soft-deleted before [cutoffMs] and clears their goal
  /// links. Returns how many went.
  int sweepDeleted(int cutoffMs) {
    final stale = habits
        .where((h) => h.deletedAt > 0 && h.deletedAt < cutoffMs)
        .map((h) => h.id)
        .toSet();
    if (stale.isEmpty) return 0;
    for (final g in goals) {
      if (!stale.contains(g.habitId)) continue;
      g.color = hueOfGoal(g).name;
      g.habitId = null;
    }
    habits.removeWhere((h) => stale.contains(h.id));
    return stale.length;
  }

  // ── Days ────────────────────────────────────────────────────────────

  /// Catching up on a day before the habit began means it began earlier.
  void _startingBy(Habit habit, int epochDay) {
    if (epochDay < habit.createdAt) habit.createdAt = epochDay;
  }

  /// Days from before a goal began are history, not progress.
  void _moveLinkedGoals(Habit habit, int epochDay, bool wasDone, bool nowDone) {
    if (wasDone == nowDone) return;
    for (final g in goals) {
      if (g.habitId == habit.id && epochDay >= g.createdAt) {
        g.moveBy(nowDone ? 1 : -1);
      }
    }
  }

  void _write(Habit habit, int epochDay, bool wasDone, HabitDay? day) {
    if (day == null) {
      habit.days.remove(epochDay);
    } else {
      habit.days[epochDay] = day;
    }
    _moveLinkedGoals(
      habit,
      epochDay,
      wasDone,
      day?.isDone(habit.goal) ?? false,
    );
  }

  /// Done ↔ not done for one day. Counted habits go straight to their target;
  /// partial or skipped days become done. Off-schedule days stay checkable:
  /// a rest-day tap is a catch-up. Returns whether the day is now done.
  bool toggle(Habit habit, int epochDay) {
    final existing = habit.days[epochDay];
    final wasDone = existing?.isDone(habit.goal) ?? false;
    HabitDay? next;
    if (wasDone) {
      next = existing!.note.isNotEmpty ? existing.copyWith(amount: 0) : null;
    } else {
      _startingBy(habit, epochDay);
      next = HabitDay(amount: habit.goal, note: existing?.note ?? '');
    }
    _write(habit, epochDay, wasDone, next);
    return !wasDone;
  }

  /// Sets how much of a counted habit was done. Returns whether it's done.
  bool setAmount(Habit habit, int epochDay, int amount) {
    final existing = habit.days[epochDay];
    final wasDone = existing?.isDone(habit.goal) ?? false;
    final value = amount.clamp(0, habit.goal * 10);
    if (value > 0) _startingBy(habit, epochDay);
    final note = existing?.note ?? '';
    final next = value == 0 && note.isEmpty
        ? null
        : HabitDay(amount: value, note: note);
    _write(habit, epochDay, wasDone, next);
    return next?.isDone(habit.goal) ?? false;
  }

  /// One more (or one fewer) of a counted habit.
  bool step(Habit habit, int epochDay, int delta) =>
      setAmount(habit, epochDay, habit.amountOn(epochDay) + delta);

  /// Skips a day on purpose, or un-skips it. A skipped day is a rest day: it
  /// neither extends nor breaks the run. Returns whether it's now skipped.
  bool toggleSkip(Habit habit, int epochDay) {
    final existing = habit.days[epochDay];
    final wasDone = existing?.isDone(habit.goal) ?? false;
    final nowSkipped = !(existing?.skipped ?? false);
    final HabitDay? next;
    if (nowSkipped) {
      next = HabitDay(amount: 0, skipped: true, note: existing?.note ?? '');
    } else {
      next = (existing?.note.isNotEmpty ?? false)
          ? existing!.copyWith(skipped: false, amount: 0)
          : null;
    }
    _write(habit, epochDay, wasDone, next);
    return nowSkipped;
  }

  /// Nothing happened that day after all; a note written on it stays.
  void clearDay(Habit habit, int epochDay) {
    final existing = habit.days[epochDay];
    if (existing == null) return;
    _write(
      habit,
      epochDay,
      existing.isDone(habit.goal),
      existing.note.isEmpty
          ? null
          : HabitDay(amount: 0, note: existing.note),
    );
  }

  /// A planned pause before a fresh start: every open scheduled day from
  /// [from] up to (not including) [restartOn] becomes a rest day.
  void restUntil(Habit habit, int from, int restartOn) {
    for (var day = from; day < restartOn; day++) {
      if (!habit.onSchedule(day) || habit.days.containsKey(day)) continue;
      toggleSkip(habit, day);
    }
  }

  /// Checks a habit in if it isn't already; never unchecks. True if newly
  /// done (the reminder's and widget's Done).
  bool markDone(Habit habit, int epochDay) {
    if (habit.isDoneOn(epochDay)) return false;
    return toggle(habit, epochDay);
  }

  /// Writes a note on a day that has an entry; a day with nothing has
  /// nowhere to hold one.
  void setNote(Habit habit, int epochDay, String note) {
    final existing = habit.days[epochDay];
    if (existing == null) return;
    habit.days[epochDay] = existing.copyWith(note: note.trim());
  }

  /// Records an answer to the automaticity question (one per day).
  void answerCheck(Habit habit, int epochDay, int score) {
    habit.checks
      ..removeWhere((c) => c.epochDay == epochDay)
      ..add(
        AutomaticityCheck(
          epochDay,
          score.clamp(AutomaticityMath.minScore, AutomaticityMath.maxScore),
        ),
      );
  }

  /// "Not now": the question comes back the next day.
  void putOffCheck(Habit habit, int epochDay) => habit.checkPutOff = epochDay;

  void setDayNote(int epochDay, String text) {
    final t = text.trim();
    if (t.isEmpty) {
      dayNotes.remove(epochDay);
    } else {
      dayNotes[epochDay] = t;
    }
  }

  // ── Goals ───────────────────────────────────────────────────────────

  Goal addGoal(Goal goal) {
    goal.sortOrder = goals.isEmpty
        ? 0
        : goals.map((g) => g.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
    if (goal.habitId == null && HabitHue.byName(goal.color) == null) {
      goal.color = nextColor.name;
    }
    // Done already today: today counts.
    final habit = goal.habitId == null ? null : byId(goal.habitId!);
    if (habit != null && habit.isDoneOn(goal.createdAt)) goal.moveBy(1);
    goals.add(goal);
    return goal;
  }

  /// In order, the ones reached last.
  List<Goal> get shownGoals =>
      [...goals]..sort(
        (a, b) => a.isCompleted == b.isCompleted
            ? a.sortOrder.compareTo(b.sortOrder)
            : a.isCompleted
            ? 1
            : -1,
      );

  // ── Across habits ───────────────────────────────────────────────────

  /// What the day's latest check-in in [habit] earned, for the moment after
  /// a tap: a comeback after a miss, or the day that finished a repair.
  CheckInMoment momentAfterCheckIn(Habit habit, int epochDay) {
    final done = habit.doneDays;
    if (!done.contains(epochDay)) return const CheckInMoment();
    if (habit.isWeekly) {
      return CheckInMoment(
        comeback: RecoveryMath.isWeekComeback(
          done,
          epochDay,
          habit.timesPerWeek,
        ),
      );
    }
    return CheckInMoment(
      comeback: RecoveryMath.isComeback(done, epochDay, habit.isScheduledOn),
      repaired: RecoveryMath.repairCompletedOn(
        done,
        epochDay,
        habit.isScheduledOn,
      ),
    );
  }

  /// The overall run of active days: any done habit makes a day active, and
  /// a day where everything touched was skipped is a rest day.
  (int current, int longest) overallStreaks(int today) {
    final active = <int>{};
    final skipped = <int>{};
    for (final h in habits.where((h) => !h.isDeleted)) {
      active.addAll(h.doneDays);
      skipped.addAll(h.skipDays);
    }
    return StreakMath.overallStreaks(
      active,
      today,
      restDays: skipped.difference(active),
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'habits': [for (final h in habits) h.toJson()],
    'goals': [for (final g in goals) g.toJson()],
    if (dayNotes.isNotEmpty)
      'dayNotes': {for (final e in dayNotes.entries) '${e.key}': e.value},
  };

  factory HabitBook.fromJson(Map<String, dynamic> json) => HabitBook(
    habits: [
      for (final h in json['habits'] as List? ?? const [])
        Habit.fromJson((h as Map).cast<String, dynamic>()),
    ],
    goals: [
      for (final g in json['goals'] as List? ?? const [])
        Goal.fromJson((g as Map).cast<String, dynamic>()),
    ],
    dayNotes: {
      for (final e in (json['dayNotes'] as Map? ?? const {}).entries)
        int.parse(e.key as String): e.value as String,
    },
  );
}

/// What a check-in earned, for the feedback right after it.
class CheckInMoment {
  final bool comeback;

  /// The missed day this check-in repaired, if it did.
  final int? repaired;

  const CheckInMoment({this.comeback = false, this.repaired});
}
