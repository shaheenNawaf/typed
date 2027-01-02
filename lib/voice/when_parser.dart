import '../utils/date_format.dart';

/// When a spoken task is due, resolved against the day it was said.
class SpokenWhen {
  /// The calendar day (time of day zeroed).
  final DateTime day;

  /// Hour and minute when a clock time was said ("at 3", "3:30 pm").
  final int? hour;
  final int? minute;

  /// "morning", "afternoon", "evening" or "tonight" when said without a
  /// clock time.
  final String? partOfDay;

  /// How long it takes, in minutes, when an end was said ("2 to 3 pm",
  /// "for 30 minutes"). Only with a clock time.
  final int? minutes;

  const SpokenWhen(
    this.day, {
    this.hour,
    this.minute,
    this.partOfDay,
    this.minutes,
  });

  /// When it ends: [at] plus [minutes]; null without a length.
  DateTime? get end => hour == null || minutes == null
      ? null
      : at.add(Duration(minutes: minutes!));

  /// When a reminder for it should fire: the clock time if one was said,
  /// else a sensible hour for the part of the day, else 9 AM.
  DateTime get at {
    final (h, m) = hour != null
        ? (hour!, minute ?? 0)
        : switch (partOfDay) {
            'morning' => (9, 0),
            'afternoon' => (14, 0),
            'evening' => (18, 0),
            'tonight' => (20, 0),
            _ => (9, 0),
          };
    return DateTime(day.year, day.month, day.day, h, m);
  }

  /// [label] for a picked date/time (the review sheet's date chip).
  factory SpokenWhen.fromDateTime(DateTime at, {bool hasTime = true}) =>
      SpokenWhen(
        DateTime(at.year, at.month, at.day),
        hour: hasTime ? at.hour : null,
        minute: hasTime ? at.minute : null,
      );

  /// "Mon, Oct 20", "Mon, Oct 20, 3 PM", "Mon, Oct 20, 3:30 PM",
  /// "Mon, Oct 20, 3 PM – 4 PM", "Mon, Oct 20, evening". Absolute on
  /// purpose: "tomorrow" in a note read next week would mean the wrong day.
  /// Written into notes, so always the 12-hour clock; [shown] follows the
  /// phone.
  String get label => _label(false);
  String get shown => _label(clock24);

  String _label(bool h24) {
    final date =
        '${kWeekdayNamesShort[day.weekday - 1]}, '
        '${monthShort(day.month)} ${day.day}';
    String clock(int hr, int mn) {
      if (h24) return clockText(hr, mn);
      final h = hr % 12 == 0 ? 12 : hr % 12;
      final m = mn == 0 ? '' : ':${mn.toString().padLeft(2, '0')}';
      return '$h$m ${hr < 12 ? 'AM' : 'PM'}';
    }

    if (hour != null) {
      final start = clock(hour!, minute ?? 0);
      final e = end;
      // Only a length that ends the same day is written as a range.
      if (e != null && e.day == at.day) {
        return '$date, $start – ${clock(e.hour, e.minute)}';
      }
      return '$date, $start';
    }
    if (partOfDay != null) return '$date, $partOfDay';
    return date;
  }
}

/// A task's text with its spoken date or time taken out.
class WhenMatch {
  final String text;
  final SpokenWhen when;
  const WhenMatch(this.text, this.when);
}

const _weekdays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];
const _months = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

final _weekdayRe = _weekdays.join('|');

// Tagalog day names as people say them in Taglish ("sa Biyernes"). "Linggo"
// is also "week", so it only counts with "sa", "this" or "next" before it.
const _tlWeekdays = {
  'lunes': 1,
  'martes': 2,
  'miyerkules': 3,
  'miyerkoles': 3,
  'huwebes': 4,
  'biyernes': 5,
  'byernes': 5,
  'sabado': 6,
  'linggo': 7,
};
const _tlWeekdayRe =
    r'lunes|martes|miyerk[ou]les|huwebes|bi?yernes|sabado'
    r'|(?<=\b(?:sa|this|next|ngayong)\s)linggo';

// Spanish-derived clock hours: "alas tres" is 3 o'clock.
const _alasHours = {
  'uno': 1,
  'dos': 2,
  'tres': 3,
  'kwatro': 4,
  'kuwatro': 4,
  'singko': 5,
  'sinko': 5,
  'sais': 6,
  'siyete': 7,
  'syete': 7,
  'otso': 8,
  'nuwebe': 9,
  'nwebe': 9,
  'diyes': 10,
  'dyes': 10,
  'onse': 11,
  'dose': 12,
};
final _monthRe = _months
    .map((m) => m.length > 3 ? '${m.substring(0, 3)}(?:${m.substring(3)})?' : m)
    .join('|');

// ── day phrases ───────────────────────────────────────────────────────────

final _dayPattern = RegExp(
  '\\b(?:'
  '(?<dat>(?:the\\s+)?day\\s+after\\s+tomorrow|(?:sa\\s+)?makalawa)'
  // "bukas" is also "open": not in "bukas ba", "bukas pa ba", "bukas yung".
  '|(?<tomorrow>tomorrow|tmrw|tomorow|bukas(?!\\s+(?:ba|pa\\s+ba|yung|ang|na\\s+ba)\\b))'
  '|(?<today>today|tonight|mamayang?\\s+gabi|ngayong\\s+gabi|ngayong\\s+araw|ngayon|mamaya)'
  '|(?<weekend>(?:(?:before|by|over|until|till|for)\\s+)?(?:the\\s+|this\\s+)?weekend(?!\\s+(?:plans?|trip|getaway|schedule|shift|market|sale|edition|special)\\b))'
  // "this week", "by the end of the week": the coming Friday.
  '|(?<thisweek>(?:(?:by|before|until|till)\\s+)?(?:(?:the\\s+)?end\\s+of\\s+(?:the|this)\\s+week|this\\s+week)|(?:ngayong|this)\\s+linggo)'
  '|(?<nextweek>next\\s+week|(?:sa\\s+)?susunod\\s+na\\s+linggo|next\\s+linggo)'
  '|(?<inn>in\\s+(?<n>\\d+|a|one|two|three|four|five|six|seven)\\s+(?<unit>days?|weeks?))'
  '|(?:(?<mod>this|next|on|by|before|for|until|till|sa|ngayong)\\s+)?(?<wd>$_weekdayRe|$_tlWeekdayRe)'
  '|(?:on\\s+)?(?:the\\s+)?(?<d1>\\d{1,2})(?:st|nd|rd|th)?\\s+(?:of\\s+)?(?<m1>$_monthRe)'
  '|(?:on\\s+)?(?<m2>$_monthRe)\\s+(?:the\\s+)?(?<d2>\\d{1,2})(?:st|nd|rd|th)?'
  // "on the 30th": the next time that day of the month comes round.
  '|(?:(?:on|by|before|until|till)\\s+)?the\\s+(?<d3>\\d{1,2})(?:st|nd|rd|th)'
  // …but not "the 2nd floor", "the 3rd time".
  '(?!\\s+(?:of\\s+)?(?:$_monthRe|floor|place|time|round|step|row|grade|chapter|page|item|thing|edition|attempt|try|level|year|day|week|month|quarter|half|batch|draft|version)\\b)'
  // "before end of day", "by EOD": today, 5 PM.
  '|(?<eod>(?:(?:before|by|until|till)\\s+)?(?:the\\s+)?end\\s+of\\s+(?:the\\s+)?(?:day|business)|(?:by\\s+)?eod)'
  ')\\b',
  caseSensitive: false,
);

// ── time phrases ──────────────────────────────────────────────────────────

final _timePattern = RegExp(
  r'\b(?:'
  r'(?:at|by|around|before)\s+(?<named>noon|midday|midnight)'
  r'|(?<named2>noon|midnight)'
  r'|(?:(?:at|by|around|before)\s+)?(?<h>\d{1,2})(?::(?<m>\d{2}))?\s*(?<ap>a\.?m\.?|p\.?m\.?)'
  r'|(?:at|by|around|before)\s+(?<h2>\d{1,2})(?::(?<m2>\d{2}))?(?!\s*(?:days?|weeks?|minutes?|hours?|percent|%|of\b))'
  r"|(?<o>\d{1,2})\s+o'?clock"
  // Times of day said as events: "after lunch", "after work", "first thing".
  r'|(?<lunch>(?:after|at|before)\s+lunch|lunchtime)'
  r'|(?<afterwork>after\s+work)'
  // Taglish: "alas tres", "alas-siyete ng umaga", "alas 4 y medya".
  r'|alas[\s-]+(?<alas>\d{1,2}|uno|dos|tres|ku?watro|sin?gko|sais|si?yete|otso|nu?webe|di?yes|onse|dose)(?<medya>\s+y\s+medya)?(?:\s+(?:ng|sa)\s+(?<alaspart>umaga|hapon|gabi))?'
  r'|(?:ng|sa)\s+(?<tlnoon>tanghali)'
  r'|(?:ng|sa)\s+(?<tlpart>umaga|hapon|gabi)'
  r'|(?<first>first\s+thing(?:\s+in\s+the\s+morning)?)'
  // "in the morning", "tomorrow morning" — but "take the morning off" or
  // "every morning" is not a time.
  r'|(?:in\s+the\s+|this\s+|(?<!\b(?:the|a|all|every|each|one|good|that)\s+))(?<part>morning|afternoon|evening)'
  r')\b',
  caseSensitive: false,
);

const _words = {
  'a': 1,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
};

/// Finds a spoken date and/or time in [task], resolves it against [now] and
/// returns the task with that phrase removed. Null when nothing was said.
WhenMatch? parseSpokenWhen(String task, DateTime now) {
  final m = _parse(task, now);
  if (m == null || m.text.isEmpty) return null;
  return m;
}

/// The date or time when [phrase] is nothing else ("Tomorrow", "For the
/// weekend", "Okay, on Friday"); null when it says more than that.
SpokenWhen? parseWhenOnly(String phrase, DateTime now) {
  final m = _parse(phrase, now);
  if (m == null) return null;
  final rest = m.text
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z' ]"), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !_glue.contains(w));
  return rest.isEmpty ? m.when : null;
}

const _glue = {
  'for',
  'the',
  'on',
  'at',
  'by',
  'this',
  'next',
  'so',
  'okay',
  'ok',
  'and',
  'um',
  'uh',
  'well',
  'right',
  'then',
  'also',
  'stuff',
  'things',
  'plan',
};

WhenMatch? _parse(String task, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  var text = task;
  DateTime? day;
  String? part;
  int? hour;
  int? minute;
  int? minutes;

  final d = _dayPattern.firstMatch(text);
  if (d != null) {
    day = _resolveDay(d, today, now);
    final said = d.namedGroup('today')?.toLowerCase();
    if (said == 'tonight' || (said?.endsWith('gabi') ?? false)) {
      part = 'tonight';
    }
    if (d.namedGroup('eod') != null) {
      hour = 17;
      minute = 0;
    }
    if (day != null) text = _cut(text, d);
  }

  final t = _timePattern.firstMatch(text);
  if (t != null) {
    final named = (t.namedGroup('named') ?? t.namedGroup('named2'))
        ?.toLowerCase();
    if (named != null) {
      hour = named == 'midnight' ? 0 : 12;
      minute = 0;
    } else if (t.namedGroup('lunch') != null) {
      final l = t.namedGroup('lunch')!.toLowerCase();
      hour = l.startsWith('before') ? 11 : (l.startsWith('after') ? 13 : 12);
      minute = 0;
    } else if (t.namedGroup('afterwork') != null) {
      hour = 18;
      minute = 0;
    } else if (t.namedGroup('alas') != null) {
      final raw = t.namedGroup('alas')!.toLowerCase();
      final h = int.tryParse(raw) ?? _alasHours[raw] ?? 0;
      minute = t.namedGroup('medya') != null ? 30 : 0;
      final p = t.namedGroup('alaspart')?.toLowerCase();
      // Like a bare "at 3": 1–7 is the afternoon unless "ng umaga" says not.
      hour = h < 1 || h > 12
          ? null
          : p == 'umaga'
          ? h % 12
          : (p != null || part == 'tonight' || h <= 7)
          ? (h % 12) + 12
          : h;
    } else if (t.namedGroup('tlnoon') != null) {
      hour = 12;
      minute = 0;
    } else if (t.namedGroup('tlpart') != null) {
      part = switch (t.namedGroup('tlpart')!.toLowerCase()) {
        'umaga' => 'morning',
        'hapon' => 'afternoon',
        _ => part == 'tonight' ? 'tonight' : 'evening',
      };
    } else if (t.namedGroup('first') != null) {
      hour = 9;
      minute = 0;
    } else if (t.namedGroup('h') != null) {
      hour = int.parse(t.namedGroup('h')!) % 12;
      minute = int.tryParse(t.namedGroup('m') ?? '') ?? 0;
      if (t.namedGroup('ap')!.toLowerCase().startsWith('p')) hour += 12;
    } else if (t.namedGroup('h2') != null || t.namedGroup('o') != null) {
      final h = int.parse(t.namedGroup('h2') ?? t.namedGroup('o')!);
      minute = int.tryParse(t.namedGroup('m2') ?? '') ?? 0;
      // A bare "at 3" in a to-do is almost always the afternoon; 8–11 are
      // mornings; "tonight at 9" is evening.
      hour = part == 'tonight' && h < 12
          ? h + 12
          : (h >= 1 && h <= 7)
          ? h + 12
          : h;
    } else {
      part = t.namedGroup('part')!.toLowerCase();
    }
    if (hour != null && hour > 23) hour = null;
    if (hour != null) {
      // "2 to 3 pm", "2:30-3 pm": an end right after the time…
      final after = _rangeEnd.firstMatch(text.substring(t.end));
      // …or a start right before it ("2-3pm" matched "3pm").
      final before = t.namedGroup('h') != null
          ? _rangeStart.firstMatch(text.substring(0, t.start))
          : null;
      if (after != null) {
        final end = _clockAfter(after, hour, minute ?? 0);
        if (end != null) {
          minutes = end;
          text = text.substring(0, t.end) + text.substring(t.end + after.end);
        }
      } else if (before != null) {
        final sh = int.parse(before.group(1)!);
        final sm = int.tryParse(before.group(2) ?? '') ?? 0;
        if (sh >= 1 && sh <= 12 && sm < 60) {
          // Same half of the day as the end, unless that would start after it.
          var start = (sh % 12) + (hour >= 12 ? 12 : 0);
          if (start * 60 + sm >= hour * 60 + (minute ?? 0)) start -= 12;
          if (start >= 0) {
            final len = hour * 60 + (minute ?? 0) - (start * 60 + sm);
            if (len > 0 && len <= 12 * 60) {
              minutes = len;
              hour = start;
              minute = sm;
              text = text.substring(0, before.start) + text.substring(t.start);
            }
          }
        }
      }
    }
    if (hour != null || part != null) {
      final again = _timePattern.firstMatch(text);
      text = again == null ? text : _cut(text, again);
    }
    if (hour != null && minutes == null) {
      // "for 30 minutes", "for an hour", "for 1.5 hours".
      final f = _forLength.firstMatch(text);
      if (f != null) {
        final n = f.group(1)!.toLowerCase();
        final count = n == 'a' || n == 'an' ? 1.0 : double.tryParse(n);
        final unit = f.group(2)!.toLowerCase();
        if (count != null && count > 0) {
          final len = unit.startsWith('h') ? count * 60 : count;
          if (len >= 5 && len <= 12 * 60) {
            minutes = len.round();
            text = _cut(text, f);
          }
        }
      }
    }
  }

  if (day == null && hour == null && part == null) return null;
  // A time with no day means today, or tomorrow once that time has passed.
  day ??=
      hour != null &&
          (hour < now.hour || (hour == now.hour && (minute ?? 0) <= now.minute))
      ? today.add(const Duration(days: 1))
      : today;
  if (hour != null) part = null;
  final cleaned = text
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      // Prepositions the date phrase left behind: "… before the".
      .replaceFirst(
        RegExp(
          r'(?:\s+(?:on|at|by|for|this|until|till|before|after|over|the))+$',
          caseSensitive: false,
        ),
        '',
      )
      .replaceFirst(RegExp(r'[\s,;-]+$'), '')
      .trim();
  return WhenMatch(
    cleaned,
    SpokenWhen(
      day,
      hour: hour,
      minute: hour == null ? null : minute,
      partOfDay: part,
      minutes: hour == null ? null : minutes,
    ),
  );
}

final _rangeEnd = RegExp(
  r'^\s*(?:-|–|—|to|until|till|hanggang)\s*(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?![\w:])',
  caseSensitive: false,
);
final _rangeStart = RegExp(
  r'(?<![\w:])(\d{1,2})(?::(\d{2}))?\s*(?:-|–|to|from)?\s*(?:-|–|to)\s*$',
  caseSensitive: false,
);
final _forLength = RegExp(
  r'\bfor\s+(an?|\d+(?:\.\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m)\b',
  caseSensitive: false,
);

/// Minutes from [hour]:[minute] to the end [m] said, or null when it is
/// not a sensible length (0 or past 12 hours).
int? _clockAfter(RegExpMatch m, int hour, int minute) {
  final h = int.parse(m.group(1)!);
  final mm = int.tryParse(m.group(2) ?? '') ?? 0;
  if (h < 1 || h > 12 || mm > 59) return null;
  final ap = m.group(3)?.toLowerCase();
  int endH;
  if (ap != null) {
    endH = (h % 12) + (ap.startsWith('p') ? 12 : 0);
  } else {
    // No AM/PM: the first time after the start that the clock says it.
    endH = h % 12;
    while (endH * 60 + mm <= hour * 60 + minute) {
      endH += 12;
    }
  }
  final len = endH * 60 + mm - (hour * 60 + minute);
  return len > 0 && len <= 12 * 60 ? len : null;
}

String _cut(String text, RegExpMatch m) =>
    (text.substring(0, m.start) + text.substring(m.end)).trim();

DateTime? _resolveDay(RegExpMatch d, DateTime today, DateTime now) {
  if (d.namedGroup('dat') != null) return today.add(const Duration(days: 2));
  if (d.namedGroup('tomorrow') != null) {
    return today.add(const Duration(days: 1));
  }
  if (d.namedGroup('today') != null) return today;
  if (d.namedGroup('weekend') != null) {
    // "before the weekend": the Friday.
    if (d.namedGroup('weekend')!.toLowerCase().startsWith('before')) {
      return today.add(Duration(days: (DateTime.friday - today.weekday) % 7));
    }
    // The coming Saturday (today, if it is Saturday).
    return today.add(Duration(days: (DateTime.saturday - today.weekday) % 7));
  }
  if (d.namedGroup('thisweek') != null) {
    // The coming Friday; at the weekend, today.
    final ahead = DateTime.friday - today.weekday;
    return ahead >= 0 ? today.add(Duration(days: ahead)) : today;
  }
  if (d.namedGroup('nextweek') != null) {
    return today.add(Duration(days: 8 - today.weekday)); // next Monday
  }
  if (d.namedGroup('inn') != null) {
    final raw = d.namedGroup('n')!.toLowerCase();
    final n = int.tryParse(raw) ?? _words[raw] ?? 1;
    final weeks = d.namedGroup('unit')!.toLowerCase().startsWith('w');
    return today.add(Duration(days: weeks ? n * 7 : n));
  }
  final wd = d.namedGroup('wd');
  if (wd != null) {
    final name = wd.toLowerCase();
    final en = _weekdays.indexOf(name);
    final target = en >= 0 ? en + 1 : _tlWeekdays[name]!;
    var mod = d.namedGroup('mod')?.toLowerCase();
    if (mod == 'ngayong') mod = 'this';
    var ahead = (target - today.weekday) % 7;
    if (ahead == 0 && mod != 'this') ahead = 7;
    // "next Friday" said early in the week skips the one coming up.
    if (mod == 'next' && today.weekday + ahead <= 7) ahead += 7;
    return today.add(Duration(days: ahead));
  }
  if (d.namedGroup('eod') != null) return today;
  final d3 = d.namedGroup('d3');
  if (d3 != null) {
    final dayNum = int.parse(d3);
    if (dayNum < 1 || dayNum > 31) return null;
    // This month if that day is still ahead, else the next month that has it.
    for (var i = 0; i < 3; i++) {
      final date = DateTime(today.year, today.month + i, dayNum);
      if (date.day == dayNum && !date.isBefore(today)) return date;
    }
    return null;
  }
  final m = d.namedGroup('m1') ?? d.namedGroup('m2');
  final dd = d.namedGroup('d1') ?? d.namedGroup('d2');
  if (m != null && dd != null) {
    final month =
        _months.indexWhere(
          (x) => x.startsWith(m.toLowerCase().substring(0, 3)),
        ) +
        1;
    final dayNum = int.parse(dd);
    if (month < 1 || dayNum < 1 || dayNum > 31) return null;
    var date = DateTime(today.year, month, dayNum);
    if (date.month != month) return null; // Feb 31 and friends
    // A date already past this year means next year's.
    if (date.isBefore(today)) date = DateTime(today.year + 1, month, dayNum);
    return date;
  }
  return null;
}

/// Where [text] says a day or a time ("tomorrow", "at 3 pm", "bukas"), for
/// lighting those words up while the user is still speaking.
Iterable<(int, int)> spokenWhenRanges(String text) sync* {
  for (final m in _dayPattern.allMatches(text)) {
    yield (m.start, m.end);
  }
  for (final m in _timePattern.allMatches(text)) {
    yield (m.start, m.end);
  }
}
