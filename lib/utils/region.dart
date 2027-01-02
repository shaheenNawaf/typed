import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../habits/habit_dates.dart';

/// What the phone's own settings say about dates: the day a week starts on
/// and, kept in [clock24], the 12 or 24-hour clock.
abstract final class Region {
  static const _channel = MethodChannel('com.z4yed.typed/widget');

  /// Reads the first day of the week. True when it changed.
  static Future<bool> load() async {
    try {
      final day = await _channel.invokeMethod<int>('firstDayOfWeek');
      if (day == null || day == WeekStart.firstDay) return false;
      WeekStart.firstDay = day;
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // Android only; elsewhere a week starts on Monday.
      return false;
    }
  }
}

/// Calendars start their weeks where the rest of Typed does.
class RegionLocalizations extends DefaultMaterialLocalizations {
  const RegionLocalizations();

  static const LocalizationsDelegate<MaterialLocalizations> delegate =
      _RegionDelegate();

  /// 0 is Sunday.
  @override
  int get firstDayOfWeekIndex => WeekStart.firstDay % 7;
}

class _RegionDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _RegionDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const RegionLocalizations());

  @override
  bool shouldReload(_RegionDelegate old) => false;
}
