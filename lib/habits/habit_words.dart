import '../utils/date_format.dart';
import 'goal.dart';
import 'habit.dart';
import 'habit_dates.dart';
import 'habit_insights.dart' show shortHabitName;
import 'recovery_math.dart';
import 'streak_math.dart';

/// How a habit reads on screen: the words of its plan, the line under its
/// name, and its week as seven marks. No widgets, so the wording is tested
/// on its own.

final _ownLead = RegExp(
  r'^(?:after|before|when|whenever|while|during|on|at|in|once|as|every|if)\b',
  caseSensitive: false,
);

/// "After " in front of a bare cue ("dinner"). Empty when the cue brings its
/// own word ("before bed", "on waking").
String cueLead(String cue) => _ownLead.hasMatch(cue.trim()) ? '' : 'After ';

/// The cue as it starts a line: "After dinner", "Before bed".
String cuePhrase(String cue) {
  final t = cue.trim();
  return t.isEmpty ? '' : upperFirst('${cueLead(t)}$t');
}

String upperFirst(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// "Read 10 pages" inside a sentence: "read 10 pages". A name that is
/// capitals on purpose ("PT exercises") stays.
String lowerFirst(String s) {
  if (s.isEmpty) return s;
  final second = s.length > 1 ? s[1] : '';
  final capitals = second != second.toLowerCase();
  return capitals ? s : '${s[0].toLowerCase()}${s.substring(1)}';
}

const _shortDays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/// "every day", "on weekdays", "3 times a week", "on Mon, Wed and Fri".
/// [customDays] are 0 = Sunday … 6 = Saturday.
String frequencyWords(
  HabitFrequency frequency, {
  List<int> customDays = const [],
  int timesPerWeek = 3,
}) {
  switch (frequency) {
    case HabitFrequency.daily:
      return 'every day';
    case HabitFrequency.weekdays:
      return 'on weekdays';
    case HabitFrequency.weekends:
      return 'on weekends';
    case HabitFrequency.xPerWeek:
      return '${timesWords(timesPerWeek)} a week';
    case HabitFrequency.pickDays:
      final names = [
        for (final d in WeekStart.orderedDays())
          if (customDays.contains(d % 7)) _shortDays[d % 7],
      ];
      if (names.isEmpty) return 'on the days I pick';
      if (names.length == 7) return 'every day';
      if (names.length == 1) return 'on ${names.single}';
      return 'on ${names.take(names.length - 1).join(', ')} and ${names.last}';
  }
}

String timesWords(int n) => n == 1 ? 'once' : '$n times';

/// "21:30" as the phone writes times; null when it isn't a time of day.
String? clockWords(String hhmm) {
  final p = hhmm.split(':');
  final h = p.length == 2 ? int.tryParse(p[0]) : null;
  final m = p.length == 2 ? int.tryParse(p[1]) : null;
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return clockText(h, m);
}

/// The line under a habit's name: what it hangs on or how far today is, then
/// the streak. "After dinner · 12 days", "3 of 8 today · 4 days",
/// "3 a week · 2 so far".
String habitMeta(Habit habit, int today) {
  if (habit.isWeekly) {
    final n = StreakMath.weekCheckinCount(
      habit.doneDays,
      WeekStart.ofEpoch(today),
    );
    return '${habit.timesPerWeek} a week · $n so far';
  }
  final first = habit.isCounted
      ? '${habit.amountOn(today)} of ${habit.goal} today'
      : habit.cue.trim().isNotEmpty
      ? cuePhrase(habit.cue)
      : upperFirst(
          frequencyWords(habit.frequency, customDays: habit.customDays),
        );
  final streak = habit.streak(today);
  return streak == 0
      ? first
      : '$first · ${streak == 1 ? '1 day' : '$streak days'}';
}

/// One day of a habit's week.
enum HabitMark {
  done,

  /// Missed, then made up by the two days after it.
  repaired,

  /// Due today and not done yet.
  open,
  missed,

  /// Nothing was asked of this day: off schedule, rested, or before the
  /// habit began.
  rest,
  future,
}

/// The week around [today], first day first.
List<HabitMark> weekMarks(Habit habit, int today) =>
    dayMarks(habit, WeekStart.ofEpoch(today), 7, today);

/// [count] days of a habit from [start] on.
List<HabitMark> dayMarks(Habit habit, int start, int count, int today) {
  final done = habit.doneDays;
  final repaired = habit.isWeekly
      ? const <int>{}
      : RecoveryMath.repairedDays(done, today, habit.isScheduledOn);
  return [
    for (var day = start; day < start + count; day++)
      if (done.contains(day))
        HabitMark.done
      else if (day > today)
        HabitMark.future
      else if (repaired.contains(day))
        HabitMark.repaired
      else if (habit.isWeekly || !habit.isScheduledOn(day))
        HabitMark.rest
      else if (day == today)
        HabitMark.open
      else
        HabitMark.missed,
  ];
}

/// How much of this week's plan is done, 0 to 1: the ring around the icon.
double weekProgress(Habit habit, int today) {
  final start = WeekStart.ofEpoch(today);
  final done = habit.doneDays;
  final days = [for (var d = start; d < start + 7; d++) d];
  final n = days.where(done.contains).length;
  final planned = habit.isWeekly
      ? habit.timesPerWeek
      : days.where((d) => done.contains(d) || habit.isScheduledOn(d)).length;
  return planned < 1 ? 0 : (n / planned).clamp(0.0, 1.0);
}

/// Habits due today and not done. An x-per-week habit has no set day, so it
/// never counts as owed.
int habitsLeft(Iterable<Habit> habits, int today) => habits
    .where((h) => !h.isWeekly && h.isScheduledOn(today) && !h.isDoneOn(today))
    .length;

/// The habit's first time of day as (hour, minute); null for any time.
(int, int)? habitTime(Habit habit) {
  for (final t in habit.remindTimes) {
    if (clockWords(t) == null) continue;
    final p = t.split(':');
    return (int.parse(p[0]), int.parse(p[1]));
  }
  return null;
}

/// "3 of 8 glasses".
String amountWords(Habit habit, int day) => [
  '${habit.amountOn(day)} of ${habit.goal}',
  if (habit.unit.trim().isNotEmpty) habit.unit.trim(),
].join(' ');

/// The line over a habit on Home: "9:30 PM · after dinner · 12-day streak",
/// or "3 of 8 glasses · after meals" for a counted one.
String habitTodayMeta(Habit habit, int today) {
  final time = habit.remindTimes.map(clockWords).nonNulls.firstOrNull;
  final cue = lowerFirst(cuePhrase(habit.cue));
  final streak = habit.streak(today);
  final parts = [
    if (habit.isCounted) amountWords(habit, today),
    ?time,
    if (cue.isNotEmpty) cue,
    if (!habit.isCounted && streak > 1) '$streak-day streak',
  ];
  return parts.isEmpty
      ? upperFirst(
          frequencyWords(habit.frequency, customDays: habit.customDays),
        )
      : upperFirst(parts.join(' · '));
}

/// A reminder leads with the plan: "After dinner, read 10 pages".
String reminderTitle(Habit habit) {
  final cue = cuePhrase(habit.cue);
  return cue.isEmpty ? habit.name : '$cue, ${lowerFirst(habit.name)}';
}

const _verbs = {
  'brush', 'build', 'buy', 'call', 'check', 'clean', 'code', 'cook', 'cycle',
  'dance', 'do', 'draw', 'drink', 'eat', 'exercise', 'finish', 'floss', 'get',
  'go', 'hug', 'journal', 'jog', 'learn', 'lift', 'listen', 'log', 'make',
  'meditate', 'message', 'paint', 'plan', 'play', 'practice', 'practise',
  'pray', 'read', 'rest', 'review', 'ride', 'row', 'run', 'save', 'sing',
  'sketch', 'skip', 'sleep', 'spend', 'stretch', 'study', 'swim', 'take',
  'talk', 'text', 'thank', 'tidy', 'track', 'train', 'try', 'wake', 'walk',
  'wash', 'water', 'work', 'workout', 'write',
};

/// The morning after a miss: "Did you stretch yesterday?", or
/// "Gym yesterday?" for a name that isn't something you do.
String askTitle(Habit habit) {
  final name = shortHabitName(habit.name);
  return _verbs.contains(name.split(' ').first.toLowerCase())
      ? 'Did you ${lowerFirst(name)} yesterday?'
      : '$name yesterday?';
}

/// The button that counts one more: "Add a glass" for "glasses".
String addWords(String unit) {
  final many = unit.trim();
  final one = many.length > 3 && many.endsWith('ies')
      ? '${many.substring(0, many.length - 3)}y'
      : RegExp(r'(?:ss|ch|sh|x)es$').hasMatch(many)
      ? many.substring(0, many.length - 2)
      : many.endsWith('s') && !many.endsWith('ss')
      ? many.substring(0, many.length - 1)
      : many;
  if (one.isEmpty || one == 'time') return 'Add one';
  return 'Add ${RegExp(r'^(?:[aeio]|hour)', caseSensitive: false).hasMatch(one) ? 'an' : 'a'} $one';
}

/// "Wednesday made up", when being done on [today] repaired a missed day.
String? repairedWords(Habit habit, int today) {
  if (habit.isWeekly) return null;
  final missed = RecoveryMath.repairCompletedOn(
    habit.doneDays,
    today,
    habit.isScheduledOn,
  );
  if (missed == null) return null;
  final d = dateOfEpochDay(missed);
  final day = today - missed < 7
      ? weekdayName(d.weekday)
      : '${monthName(d.month).substring(0, 3)} ${d.day}';
  return '$day made up';
}

/// This month so far: days done, and days that asked for it. Today counts
/// only once it is done.
({int done, int due}) monthScore(Habit habit, int today) {
  final now = dateOfEpochDay(today);
  final first = epochDayOf(DateTime(now.year, now.month));
  final doneDays = habit.doneDays;
  var done = 0, due = 0;
  for (var day = first; day <= today; day++) {
    if (doneDays.contains(day)) {
      done++;
      due++;
    } else if (day < today && habit.isScheduledOn(day)) {
      due++;
    }
  }
  return (done: done, due: due);
}

/// Keeps a phrase on one line, so a title never leaves a word alone on its
/// second.
String unbroken(String phrase) => phrase.replaceAll(' ', '\u00A0');

/// "2,000".
String grouped(int n) => n.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

/// A goal's title as its amount, for editing: "Read 24 books this year"
/// with a target of 24 is (Read, books). Anything else stays whole.
({String verb, String unit}) goalParts(Goal goal) {
  if (goal.verb.isNotEmpty) return (verb: goal.verb, unit: goal.unit);
  final m = RegExp(
    r'^(.+?)\s+([\d,]+)\s+(\S+)(?:\s+(?:this|by|in|before)\b.*)?$',
  ).firstMatch(goal.title.trim());
  return m != null &&
          int.tryParse(m[2]!.replaceAll(',', '')) == goal.targetValue
      ? (verb: m[1]!, unit: m[3]!)
      : (verb: goal.title, unit: goal.unit);
}

/// "Jun 30"; with its year once it is most of a year away.
String dueWords(DateTime due, DateTime now) {
  final day = dayLabel(due);
  return due.year != now.year && due.difference(now).inDays > 240
      ? '$day, ${due.year}'
      : day;
}

/// Quarter ends to choose from, the nearest at least two weeks off, and
/// always a year end.
List<DateTime> dueChoices(DateTime now) {
  final from = DateTime(now.year, now.month, now.day + 14);
  final ends = <DateTime>[];
  for (var q = (now.month - 1) ~/ 3; ends.length < 4; q++) {
    final end = DateTime(now.year, q * 3 + 4, 0);
    if (!end.isBefore(from)) ends.add(end);
  }
  return ends.take(3).any((d) => d.month == 12) ? ends.take(3).toList() : ends;
}

/// Where a goal stands: how much of it, its pace, and the time left. [late]
/// marks the pace as behind.
({String amount, String pace, bool late, String left}) goalWords(
  Goal goal,
  int today,
) {
  String n(double v) =>
      v == v.roundToDouble() ? grouped(v.round()) : v.toStringAsFixed(1);
  final metric = goal.tracking == GoalTracking.metric;
  final amount = metric
      ? '${n(goal.currentValue)} of ${n(goal.targetValue)}'
      : '${goal.milestones.where((m) => m.isDone).length} of '
            '${goal.milestones.length} steps';
  if (goal.isCompleted) {
    return (amount: amount, pace: 'reached', late: false, left: '');
  }
  final delta = goal.paceDelta(dateOfEpochDay(today))?.round();
  final days = epochDayOf(goal.dueDate) - today;
  return (
    amount: amount,
    pace: switch (delta) {
      null => '',
      0 => 'on pace',
      < 0 => '${grouped(-delta)} behind',
      _ => '${grouped(delta)} ahead',
    },
    late: (delta ?? 0) < 0,
    left: switch (days) {
      < 0 => 'time is up',
      0 => 'ends today',
      1 => '1 day left',
      _ => '$days days left',
    },
  );
}
