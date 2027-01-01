import 'dart:convert';

import 'automaticity_math.dart';
import 'goal.dart';
import 'habit.dart';
import 'habit_book.dart';
import 'habit_dates.dart';

class TrackdImportException implements Exception {
  final String message;
  const TrackdImportException(this.message);
  @override
  String toString() => message;
}

class TrackdImportResult {
  final int habits;
  final int days;
  final int goals;
  const TrackdImportResult({this.habits = 0, this.days = 0, this.goals = 0});
}

/// Reads a Trackd backup (Settings › Export in Trackd) into a [HabitBook].
///
/// The file is Trackd's SQLite rows as JSON: booleans arrive as 0/1, lists
/// as delimited strings, enums as their Kotlin names. Ids become
/// `trackd_h_<id>` and friends, so importing the same file twice replaces
/// what the first import brought instead of doubling it. Focus sessions and
/// the profile are left behind: Typed has neither.
abstract final class TrackdImport {
  static const format = 'trackd-backup';
  static const maxSchema = 14;
  static const _listDelimiter = '\u001F';

  static bool looksLikeTrackd(String raw) {
    try {
      final data = jsonDecode(raw);
      return data is Map && data['format'] == format;
    } catch (_) {
      return false;
    }
  }

  /// Merges the backup in [raw] into [book]. Throws [TrackdImportException]
  /// and leaves [book] unchanged on a bad file.
  static TrackdImportResult importInto(
    HabitBook book,
    String raw, {
    DateTime? now,
  }) {
    final Map<String, dynamic> root;
    try {
      root = (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      throw const TrackdImportException("That file isn't a Trackd backup.");
    }
    if (root['format'] != format) {
      throw const TrackdImportException("That file isn't a Trackd backup.");
    }
    if ((root['schema'] as num? ?? 0) > maxSchema) {
      throw const TrackdImportException(
        'This backup is from a newer Trackd than Typed knows.',
      );
    }
    final tables = (root['tables'] as Map?)?.cast<String, dynamic>();
    if (tables == null) {
      throw const TrackdImportException('The backup is empty.');
    }

    final today = now ?? DateTime.now();
    final todayDay = epochDayOf(today);
    List<Map<String, dynamic>> rows(String table) => [
      for (final r in tables[table] as List? ?? const [])
        (r as Map).cast<String, dynamic>(),
    ];
    int asInt(Object? v, [int fallback = 0]) =>
        v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
    bool asBool(Object? v) => v == true || (v is num && v != 0);
    String asString(Object? v) => v == null ? '' : '$v';

    final HabitBook parsed;
    try {
      // Days, checks and notes by Trackd habit id.
      final daysByHabit = <int, Map<int, HabitDay>>{};
      for (final r in rows('habit_checkins')) {
        daysByHabit.putIfAbsent(asInt(r['habitId']), () => {})[asInt(
          r['epochDay'],
        )] = HabitDay(
          amount: asInt(r['amount'], 1),
          skipped: asBool(r['skipped']),
          note: asString(r['note']).trim(),
        );
      }
      final checksByHabit = <int, List<AutomaticityCheck>>{};
      for (final r in rows('habit_checks')) {
        checksByHabit
            .putIfAbsent(asInt(r['habitId']), () => [])
            .add(AutomaticityCheck(asInt(r['epochDay']), asInt(r['score'])));
      }

      final habits = <Habit>[];
      for (final r in rows('habits')) {
        // A habit deleted in Trackd stays deleted.
        if (asInt(r['deletedAt']) > 0) continue;
        final id = asInt(r['id']);
        final days = daysByHabit[id] ?? {};
        var createdAt = asInt(r['createdAt']);
        if (createdAt == 0) {
          // Older backups predate the column: start at the first check-in.
          createdAt = days.isEmpty
              ? todayDay
              : days.keys.reduce((a, b) => a < b ? a : b);
        }
        var archivedAt = asInt(r['archivedAt']);
        if (archivedAt == 0 && asBool(r['isArchived'])) archivedAt = todayDay;
        final customRaw = asString(r['customDays']);
        final remindRaw = asString(r['remindTimes']);
        habits.add(
          Habit(
            id: 'trackd_h_$id',
            name: asString(r['name']),
            icon: asString(r['emoji']),
            color: asString(r['colorHex']),
            frequency: _frequency(asString(r['frequency'])),
            customDays: customRaw.trim().isEmpty
                ? []
                : [
                    for (final t in customRaw.split(','))
                      if (int.tryParse(t.trim()) != null) int.parse(t.trim()),
                  ],
            timesPerWeek: asInt(r['timesPerWeek'], 3),
            remindTimes: remindRaw.isEmpty
                ? []
                : remindRaw.split(_listDelimiter),
            remind: remindRaw.isNotEmpty,
            cue: asString(r['cue']),
            sortOrder: asInt(r['sortOrder']),
            createdAt: createdAt,
            archivedAt: archivedAt,
            target: asInt(r['target'], 1),
            unit: asString(r['unit']),
            days: days,
            checks: checksByHabit[id] ?? [],
          ),
        );
      }
      final keptHabits = {for (final h in habits) h.id};

      final milestonesByGoal = <int, List<Milestone>>{};
      for (final r in rows('milestones')) {
        milestonesByGoal
            .putIfAbsent(asInt(r['goalId']), () => [])
            .add(
              Milestone(
                id: 'trackd_m_${asInt(r['id'])}',
                title: asString(r['title']),
                isDone: asBool(r['isDone']),
                sortOrder: asInt(r['sortOrder']),
              ),
            );
      }

      final goals = <Goal>[];
      for (final r in rows('goals')) {
        final id = asInt(r['id']);
        final horizon = _horizon(asString(r['timeHorizon']));
        var createdAt = asInt(r['createdAt']);
        if (createdAt == 0) {
          createdAt = epochDayOf(switch (horizon) {
            TimeHorizon.quarterly => DateTime(
              today.year,
              ((today.month - 1) ~/ 3) * 3 + 1,
              1,
            ),
            TimeHorizon.yearly => DateTime(today.year, 1, 1),
            _ => today,
          });
        }
        final habitRef = r['habitId'];
        final habitId = habitRef == null ? null : 'trackd_h_${asInt(habitRef)}';
        goals.add(
          Goal(
            id: 'trackd_g_$id',
            title: asString(r['title']),
            lifeArea: _lifeArea(asString(r['lifeArea'])),
            horizon: horizon,
            tracking: asString(r['trackingType']) == 'MILESTONE'
                ? GoalTracking.milestone
                : GoalTracking.metric,
            targetValue: (r['targetValue'] as num?)?.toDouble() ?? 100,
            currentValue: (r['currentValue'] as num?)?.toDouble() ?? 0,
            isCompleted: asBool(r['isCompleted']),
            sortOrder: asInt(r['sortOrder']),
            habitId: keptHabits.contains(habitId) ? habitId : null,
            createdAt: createdAt,
            milestones: milestonesByGoal[id] ?? [],
          ),
        );
      }

      final dayNotes = <int, String>{
        for (final r in rows('day_notes'))
          if (asString(r['text']).trim().isNotEmpty)
            asInt(r['epochDay']): asString(r['text']).trim(),
      };
      parsed = HabitBook(habits: habits, goals: goals, dayNotes: dayNotes);
    } catch (e) {
      throw TrackdImportException("The backup couldn't be read: $e");
    }

    // Merge: a re-import replaces what the last one brought; the rest stays.
    final ids = {for (final h in parsed.habits) h.id};
    final goalIds = {for (final g in parsed.goals) g.id};
    final offset = book.habits.isEmpty
        ? 0
        : book.habits.map((h) => h.sortOrder).reduce((a, b) => a > b ? a : b) +
              1;
    book.habits
      ..removeWhere((h) => ids.contains(h.id))
      ..addAll(parsed.habits.map((h) => h..sortOrder += offset));
    book.goals
      ..removeWhere((g) => goalIds.contains(g.id))
      ..addAll(parsed.goals);
    book.giveColors();
    parsed.dayNotes.forEach((day, text) {
      book.dayNotes.putIfAbsent(day, () => text);
    });

    return TrackdImportResult(
      habits: parsed.habits.length,
      days: parsed.habits.fold(0, (n, h) => n + h.days.length),
      goals: parsed.goals.length,
    );
  }

  static HabitFrequency _frequency(String name) => switch (name) {
    'WEEKDAYS' => HabitFrequency.weekdays,
    'WEEKENDS' => HabitFrequency.weekends,
    'PICK_DAYS' => HabitFrequency.pickDays,
    'X_PER_WEEK' => HabitFrequency.xPerWeek,
    _ => HabitFrequency.daily,
  };

  static TimeHorizon _horizon(String name) => switch (name) {
    'YEARLY' => TimeHorizon.yearly,
    'TWO_YEAR' => TimeHorizon.twoYear,
    'THREE_YEAR' => TimeHorizon.threeYear,
    _ => TimeHorizon.quarterly,
  };

  static LifeArea _lifeArea(String name) => switch (name) {
    'FINANCIAL' => LifeArea.financial,
    'HEALTH' => LifeArea.health,
    _ => LifeArea.growth,
  };
}
