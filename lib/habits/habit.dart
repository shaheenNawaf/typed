import 'automaticity_math.dart';
import 'habit_dates.dart';
import 'recovery_math.dart';
import 'streak_math.dart';

enum HabitFrequency { daily, weekdays, weekends, pickDays, xPerWeek }

/// One day of a habit: how much was done, whether it was skipped on purpose,
/// and the line written with it ("only 6 pages, still counts").
class HabitDay {
  final int amount;
  final bool skipped;
  final String note;

  const HabitDay({this.amount = 1, this.skipped = false, this.note = ''});

  bool isDone(int target) => !skipped && amount >= (target < 1 ? 1 : target);

  HabitDay copyWith({int? amount, bool? skipped, String? note}) => HabitDay(
    amount: amount ?? this.amount,
    skipped: skipped ?? this.skipped,
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => {
    if (amount != 1) 'amount': amount,
    if (skipped) 'skipped': true,
    if (note.isNotEmpty) 'note': note,
  };

  factory HabitDay.fromJson(Map<String, dynamic> json) => HabitDay(
    amount: json['amount'] as int? ?? 1,
    skipped: json['skipped'] as bool? ?? false,
    note: json['note'] as String? ?? '',
  );
}

/// A habit written as a plan: "After dinner [cue], I will read 10 pages
/// [name] at 9:30 PM, every day."
class Habit {
  final String id;
  String name;

  /// A drawn icon key or an emoji.
  String icon;

  /// A palette key or a hex colour.
  String color;
  HabitFrequency frequency;

  /// For [HabitFrequency.pickDays]: 0 = Sunday … 6 = Saturday (Trackd's).
  List<int> customDays;
  int timesPerWeek;

  /// Times of day as "HH:mm".
  List<String> remindTimes;

  /// Whether those times ring.
  bool remind;

  /// Keep ringing even though the habit runs on its own.
  bool remindAnyway;

  /// The reminder stays on the lock screen until the habit is done.
  bool keepReminder;

  /// The user's own "when/where" ("after morning coffee"). Reminders lead
  /// with it so they read as the user's plan, not a generic ping.
  String cue;
  int sortOrder;

  /// Epoch day the habit began. Days before it are "not yet", never "missed".
  int createdAt;

  /// Epoch day it was archived, 0 = active.
  int archivedAt;

  /// Wall-clock ms when soft-deleted, 0 = not deleted. Kept so Undo can
  /// restore it with its history.
  int deletedAt;

  /// How much makes a day done: 1 for a plain habit, 8 for "8 glasses".
  int target;

  /// What [target] counts ("glasses"); empty for a plain habit.
  String unit;

  /// Every day the habit was touched, by epoch day.
  final Map<int, HabitDay> days;

  /// Answers to the automaticity question.
  final List<AutomaticityCheck> checks;

  /// Epoch day the question was last put off ("Not now"), 0 = never.
  int checkPutOff;

  Habit({
    required this.id,
    required this.name,
    this.icon = '',
    this.color = '',
    this.frequency = HabitFrequency.daily,
    List<int>? customDays,
    this.timesPerWeek = 3,
    List<String>? remindTimes,
    this.remind = false,
    this.remindAnyway = false,
    this.keepReminder = false,
    this.cue = '',
    this.sortOrder = 0,
    required this.createdAt,
    this.archivedAt = 0,
    this.deletedAt = 0,
    this.target = 1,
    this.unit = '',
    Map<int, HabitDay>? days,
    List<AutomaticityCheck>? checks,
    this.checkPutOff = 0,
  }) : customDays = customDays ?? [],
       remindTimes = remindTimes ?? [],
       days = days ?? {},
       checks = checks ?? [];

  /// The amount that makes a day done; never less than one.
  int get goal => target < 1 ? 1 : target;

  /// [icon] is an emoji (Trackd's) rather than a drawn one.
  bool get hasEmoji => icon.isNotEmpty && icon.runes.every((r) => r > 127);

  bool get isCounted => target > 1;
  bool get isArchived => archivedAt > 0;
  bool get isDeleted => deletedAt > 0;
  bool get isWeekly => frequency == HabitFrequency.xPerWeek;

  /// Days done: target reached and not skipped.
  Set<int> get doneDays => {
    for (final e in days.entries)
      if (e.value.isDone(goal)) e.key,
  };

  /// Days skipped on purpose; they count as rest days.
  Set<int> get skipDays => {
    for (final e in days.entries)
      if (e.value.skipped) e.key,
  };

  int? get firstDone {
    final done = doneDays;
    return done.isEmpty ? null : done.reduce((a, b) => a < b ? a : b);
  }

  /// The habit's own schedule, ignoring skips. A habit has days only between
  /// when it began and when it was archived.
  bool onSchedule(int epochDay) {
    if (epochDay < createdAt) return false;
    if (archivedAt > 0 && epochDay >= archivedAt) return false;
    final weekday = dateOfEpochDay(epochDay).weekday; // Mon 1 … Sun 7
    return switch (frequency) {
      HabitFrequency.daily => true,
      HabitFrequency.weekdays => weekday <= 5,
      HabitFrequency.weekends => weekday >= 6,
      HabitFrequency.pickDays => customDays.contains(weekday % 7),
      HabitFrequency.xPerWeek => true,
    };
  }

  /// Whether the habit is due on [epochDay]: on schedule and not skipped.
  bool isScheduledOn(int epochDay) =>
      onSchedule(epochDay) && !(days[epochDay]?.skipped ?? false);

  bool isDoneOn(int epochDay) => days[epochDay]?.isDone(goal) ?? false;

  /// How much was done on [epochDay] (0 when skipped or untouched).
  int amountOn(int epochDay) {
    final d = days[epochDay];
    return d == null || d.skipped ? 0 : d.amount;
  }

  /// The current run: satisfied weeks for an x-per-week habit, otherwise
  /// scheduled days, with a single repaired miss carrying the run on.
  int streak(int today) => isWeekly
      ? StreakMath.weekRunStreak(doneDays, today, timesPerWeek)
      : RecoveryMath.runStreak(doneDays, today, isScheduledOn);

  /// The longest run, in the same unit as [streak].
  int bestRun(int today) => isWeekly
      ? StreakMath.longestWeekRun(doneDays, today, timesPerWeek, createdAt)
      : RecoveryMath.bestRun(doneDays, today, isScheduledOn);

  int lapseLength(int today) =>
      RecoveryMath.lapseLength(doneDays, skipDays, today, onSchedule);

  bool get isAutomatic => AutomaticityMath.isAutomatic(checks);

  bool remindersFaded(int today) =>
      AutomaticityMath.remindersFaded(checks, lapseLength(today));

  /// Reminders are on but quiet, as the habit runs on its own.
  bool remindersRest(int today) =>
      remind && !remindAnyway && remindersFaded(today);

  bool isCheckDue(int today) =>
      checkPutOff != today &&
      AutomaticityMath.isCheckDue(firstDone, checks, today);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'color': color,
    'frequency': frequency.name,
    if (customDays.isNotEmpty) 'customDays': customDays,
    'timesPerWeek': timesPerWeek,
    if (remindTimes.isNotEmpty) 'remindTimes': remindTimes,
    if (remind) 'remind': true,
    if (remindAnyway) 'remindAnyway': true,
    if (keepReminder) 'keepReminder': true,
    if (cue.isNotEmpty) 'cue': cue,
    'sortOrder': sortOrder,
    'createdAt': createdAt,
    if (archivedAt > 0) 'archivedAt': archivedAt,
    if (deletedAt > 0) 'deletedAt': deletedAt,
    if (target != 1) 'target': target,
    if (unit.isNotEmpty) 'unit': unit,
    'days': {for (final e in days.entries) '${e.key}': e.value.toJson()},
    if (checks.isNotEmpty) 'checks': [for (final c in checks) c.toJson()],
    if (checkPutOff > 0) 'checkPutOff': checkPutOff,
  };

  factory Habit.fromJson(Map<String, dynamic> json) => Habit(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    icon: json['icon'] as String? ?? '',
    color: json['color'] as String? ?? '',
    frequency: HabitFrequency.values.firstWhere(
      (f) => f.name == json['frequency'],
      orElse: () => HabitFrequency.daily,
    ),
    customDays: [
      for (final d in json['customDays'] as List? ?? const []) d as int,
    ],
    timesPerWeek: json['timesPerWeek'] as int? ?? 3,
    remindTimes: [
      for (final t in json['remindTimes'] as List? ?? const []) t as String,
    ],
    remind: json['remind'] as bool? ?? false,
    remindAnyway: json['remindAnyway'] as bool? ?? false,
    keepReminder: json['keepReminder'] as bool? ?? false,
    cue: json['cue'] as String? ?? '',
    sortOrder: json['sortOrder'] as int? ?? 0,
    createdAt: json['createdAt'] as int? ?? todayEpochDay(),
    archivedAt: json['archivedAt'] as int? ?? 0,
    deletedAt: json['deletedAt'] as int? ?? 0,
    target: json['target'] as int? ?? 1,
    unit: json['unit'] as String? ?? '',
    days: {
      for (final e in (json['days'] as Map? ?? const {}).entries)
        int.parse(e.key as String): HabitDay.fromJson(
          (e.value as Map).cast<String, dynamic>(),
        ),
    },
    checks: [
      for (final c in json['checks'] as List? ?? const [])
        AutomaticityCheck.fromJson((c as Map).cast<String, dynamic>()),
    ],
    checkPutOff: json['checkPutOff'] as int? ?? 0,
  );
}
