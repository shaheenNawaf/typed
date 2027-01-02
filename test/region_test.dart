import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_words.dart';
import 'package:typed/home/week_recap.dart';
import 'package:typed/utils/date_format.dart';
import 'package:typed/utils/region.dart';
import 'package:typed/utils/task_dates.dart';
import 'package:typed/voice/when_parser.dart';

void main() {
  tearDown(() {
    WeekStart.firstDay = DateTime.monday;
    clock24 = false;
  });

  test('a week starts on the day the phone says', () {
    final friday = DateTime(2027, 1, 1);
    expect(WeekStart.of(friday), DateTime(2026, 12, 28));
    expect(WeekStart.orderedDays(), [1, 2, 3, 4, 5, 6, 7]);
    WeekStart.firstDay = DateTime.sunday;
    expect(WeekStart.of(friday), DateTime(2026, 12, 27));
    expect(const RegionLocalizations().firstDayOfWeekIndex, 0);
    WeekStart.firstDay = DateTime.saturday;
    expect(WeekStart.of(friday), DateTime(2026, 12, 26));
    expect(WeekStart.daysLeft(friday), 1);
    expect(WeekStart.orderedDays(), [6, 7, 1, 2, 3, 4, 5]);
    expect(const RegionLocalizations().firstDayOfWeekIndex, 6);
  });

  test('the look back covers the phone’s own week', () {
    WeekStart.firstDay = DateTime.sunday;
    final r = buildWeekRecap([], {}, DateTime(2027, 1, 3, 9));
    expect(r.start, DateTime(2026, 12, 27));
    expect(r.end, DateTime(2027, 1, 2));
  });

  test('times follow the clock; what notes keep does not', () {
    final at = SpokenWhen(
      DateTime(2027, 1, 1),
      hour: 14,
      minute: 5,
      minutes: 30,
    );
    expect(clockRange(at), '2:05 – 2:35 PM');
    expect(clockWords('00:15'), '12:15 AM');
    clock24 = true;
    expect(clockRange(at), '14:05 – 14:35');
    expect(clockWords('00:15'), '00:15');
    expect(at.label, 'Fri, Jan 1, 2:05 PM – 2:35 PM');
    expect(at.shown, 'Fri, Jan 1, 14:05 – 14:35');
    expect(parseTaskLabel(at.label, DateTime(2027, 1, 1))?.hour, 14);
  });

  test('the morning question', () {
    String ask(String name) => askTitle(Habit(id: 'h', name: name, createdAt: 0));
    expect(ask('Stretch for 5 minutes'), 'Did you stretch yesterday?');
    expect(ask('Read 10 pages'), 'Did you read yesterday?');
    expect(ask('Gym'), 'Gym yesterday?');
  });

  testWidgets('a date picker starts its weeks there too', (t) async {
    WeekStart.firstDay = DateTime.saturday;
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [RegionLocalizations.delegate],
        home: Builder(
          builder: (context) => Text(
            '${MaterialLocalizations.of(context).firstDayOfWeekIndex}',
          ),
        ),
      ),
    );
    expect(find.text('6'), findsOneWidget);
  });
}
