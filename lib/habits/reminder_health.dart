import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone setting reminders depend on.
enum ReminderNeed {
  notifications('Turn on notifications', 'They are off for Typed'),
  exact('Allow alarms and reminders', 'So they ring on the minute'),
  battery('Let Typed run in the background', 'Tap Battery, then Unrestricted'),
  autostart('Let Typed start by itself', 'Find Typed in the list and turn it on');

  final String title;
  final String how;
  const ReminderNeed(this.title, this.how);
}

/// Whether the phone lets reminders through (ReminderHealth.kt).
class ReminderHealth {
  /// One came very late, or couldn't be shown.
  final bool missed;
  final String brand;

  /// What isn't right yet. [ReminderNeed.autostart] can't be read, so it
  /// stays in on the phones that have it.
  final Set<ReminderNeed> needs;

  const ReminderHealth({
    required this.missed,
    required this.brand,
    required this.needs,
  });

  static const _channel = MethodChannel('com.z4yed.typed/widget');
  static const _hiddenKey = 'reminder_help_hidden_v1';

  static Future<ReminderHealth?> read() async {
    try {
      final m = await _channel.invokeMapMethod<String, Object?>(
        'reminderHealth',
      );
      if (m == null) return null;
      return ReminderHealth(
        missed: m['missed'] == true,
        brand: m['brand'] as String? ?? '',
        needs: {
          if (m['notifications'] == false) ReminderNeed.notifications,
          if (m['exact'] == false) ReminderNeed.exact,
          if (m['battery'] == false) ReminderNeed.battery,
          if (m['autostart'] == true) ReminderNeed.autostart,
        },
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// A reminder was held back, something can be done about it, and the offer
  /// wasn't waved off before.
  static Future<bool> needsHelp() async {
    final health = await read();
    if (health == null || !health.missed || health.needs.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_hiddenKey) ?? false);
  }

  /// Offered again only if another reminder is held back.
  static Future<void> seen() => _call('reminderHealthSeen');

  /// Never offered again.
  static Future<void> hide() async {
    await seen();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hiddenKey, true);
  }

  static Future<void> open(ReminderNeed need) =>
      _call('openReminderSetting', need.name);

  static Future<void> _call(String method, [Object? argument]) async {
    try {
      await _channel.invokeMethod<void>(method, argument);
    } on PlatformException {
      // Nothing to lose: the row shows again.
    } on MissingPluginException {
      // Android only.
    }
  }
}
