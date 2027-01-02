import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/task_icon.dart';
import 'habit.dart';
import 'habit_book.dart';
import 'habit_insights.dart';
import 'habit_words.dart';
import 'recovery_math.dart';

/// Habits outside the app: the Habits and Today widgets and the reminders
/// (HabitStore.kt, HabitsWidget.kt, HabitReminders.kt). Typed hands over a
/// copy; a tap out there is queued and applied here, so the app stays the
/// only writer of the habit book.
abstract final class HabitWidget {
  static const payloadKey = 'widget_habits_v1';
  static const tapsKey = 'widget_pending_habits_v1';
  static const _channel = MethodChannel('com.z4yed.typed/widget');

  /// Reminders are an Android alarm that checks the habit as it goes off.
  static bool get canRemind =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> push(HabitBook book, int today) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(payloadKey, jsonEncode(habitsPayload(book, today)));
    try {
      await _channel.invokeMethod<void>('refreshWidgets');
    } on PlatformException {
      // Widgets are optional.
    } on MissingPluginException {
      // And Android only.
    }
  }

  /// Applies taps made outside the app. True when the book changed.
  static Future<bool> drain(HabitBook book) async {
    final prefs = await SharedPreferences.getInstance();
    // Written behind the plugin's in-memory copy.
    await prefs.reload();
    final raw = prefs.getString(tapsKey);
    if (raw == null || raw.isEmpty) return false;
    await prefs.remove(tapsKey);
    return applyHabitTaps(book, raw);
  }
}

/// Each tap says what a day's amount became, so a repeat changes nothing.
bool applyHabitTaps(HabitBook book, String raw) {
  final List<dynamic> taps;
  try {
    taps = jsonDecode(raw) as List;
  } catch (_) {
    return false;
  }
  var changed = false;
  for (final tap in taps) {
    if (tap case {'id': String id, 'day': int day, 'amount': int amount}) {
      final habit = book.active.where((h) => h.id == id).firstOrNull;
      if (habit == null || habit.amountOn(day) == amount) continue;
      book.setAmount(habit, day, amount);
      changed = true;
    }
  }
  return changed;
}

/// What the Android side needs to draw and remind for days on its own.
Map<String, dynamic> habitsPayload(HabitBook book, int today) => {
  'habits': [
    for (final h in book.active)
      {
        'id': h.id,
        'name': h.name,
        'short': shortHabitName(h.name),
        if (h.hasEmoji)
          'emoji': h.icon
        else
          'glyph': habitIcon(h.name).codePoint,
        'hue': book.hueOf(h).name,
        'goal': h.goal,
        'unit': h.unit.trim(),
        'weekly': h.isWeekly,
        'perWeek': h.timesPerWeek,
        // 0 = Sunday.
        'weekdays': [
          for (var d = 0; d < 7; d++)
            if (_fallsOn(h, d)) d,
        ],
        'created': h.createdAt,
        'time': ?_validTimes(h).firstOrNull,
        if (h.remind) 'remindAt': _validTimes(h),
        // Stays quiet, until two days in a row are missed.
        if (h.remind && !h.remindAnyway && h.isAutomatic) 'rests': true,
        if (h.remind && h.keepReminder) 'keep': true,
        'title': reminderTitle(h),
        if (h.cue.trim().isNotEmpty) 'cue': cuePhrase(h.cue),
        'lower': lowerFirst(h.name),
        if (h.remind) 'ask': askTitle(h),
        if (h.isCounted) 'add': addWords(h.unit),
        // The run up to yesterday; later days are counted over there.
        'run': h.streak(today) - (h.isDoneOn(today) && !h.isWeekly ? 1 : 0),
        'asOf': today,
        // What it becomes once an open day is done; a made-up miss counts.
        if (!h.isWeekly)
          'ifDone': {
            for (final day in [today - 1, today])
              if (h.isScheduledOn(day) && !h.isDoneOn(day))
                '$day': RecoveryMath.runStreak(
                  {...h.doneDays, day},
                  day,
                  h.isScheduledOn,
                ),
          },
        'days': {
          for (final e in h.days.entries)
            if (e.key >= today - 14)
              '${e.key}': e.value.skipped ? -1 : e.value.amount,
        },
      },
  ],
};

bool _fallsOn(Habit h, int weekday) => switch (h.frequency) {
  HabitFrequency.daily || HabitFrequency.xPerWeek => true,
  HabitFrequency.weekdays => weekday >= 1 && weekday <= 5,
  HabitFrequency.weekends => weekday == 0 || weekday == 6,
  HabitFrequency.pickDays => h.customDays.contains(weekday),
};

List<String> _validTimes(Habit h) => [
  for (final t in h.remindTimes)
    if (clockWords(t) != null) t,
];
