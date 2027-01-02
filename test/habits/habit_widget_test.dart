import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/habits/automaticity_math.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_widget.dart';
import 'package:typed/habits/habit_words.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = epochDayOf(DateTime(2026, 12, 11));

  Map<String, dynamic> only(HabitBook book) =>
      ((habitsPayload(book, today)['habits'] as List).single as Map)
          .cast<String, dynamic>();

  group('what the widgets get', () {
    test('a plain habit with a reminder', () {
      final book = HabitBook();
      book
          .create(
            name: 'Read 10 pages',
            cue: 'dinner',
            remindTimes: ['21:30', 'soon'],
            remind: true,
            today: today - 30,
          )
          .days
          .addAll({
            today - 20: const HabitDay(),
            today - 2: const HabitDay(),
            today - 1: const HabitDay(),
            today: const HabitDay(),
          });
      final h = only(book);
      expect(h['short'], 'Read');
      expect(h['title'], 'After dinner, read 10 pages');
      expect(h['cue'], 'After dinner');
      expect(h.containsKey('keep'), isFalse);
      expect(h['time'], '21:30');
      expect(h['remindAt'], ['21:30']);
      expect(h['run'], 2, reason: 'today is counted over there');
      expect(h['days'].keys, ['${today - 2}', '${today - 1}', '$today']);
      expect(h['weekdays'], [0, 1, 2, 3, 4, 5, 6]);
      expect(h.containsKey('rests'), isFalse);
      expect(jsonEncode(h), isNotEmpty);
    });

    test('what the run becomes, a made-up miss included', () {
      final book = HabitBook();
      final h = book.create(name: 'Stretch', remind: true, today: today - 9);
      for (final ago in [9, 8, 7, 6, 5, 4, 3, 2]) {
        h.days[today - ago] = const HabitDay();
      }
      // Yesterday was missed: marking it goes on from eight.
      expect(only(book)['ifDone'], {'${today - 1}': 9, '$today': 1});
      h.days
        ..remove(today - 2)
        ..[today - 1] = const HabitDay();
      // Missed the day before: today makes up for it.
      expect(only(book)['ifDone'], {'$today': h.days.length + 1});
    });

    test('a time without a reminder does not ring', () {
      final book = HabitBook()
        ..create(name: 'Gym', remindTimes: ['18:00'], today: today);
      expect(only(book)['time'], '18:00');
      expect(only(book).containsKey('remindAt'), isFalse);
    });

    test('a habit that runs on its own rests, unless told otherwise', () {
      final book = HabitBook();
      final h = book.create(
        name: 'Floss',
        remindTimes: ['22:00'],
        remind: true,
        today: today - 60,
      );
      h.checks.addAll([
        AutomaticityCheck(today - 30, 6),
        AutomaticityCheck(today - 2, 7),
      ]);
      expect(only(book)['rests'], isTrue);
      h.remindAnyway = true;
      expect(only(book).containsKey('rests'), isFalse);
    });

    test('a skipped day, weekdays and the button of a counted habit', () {
      final book = HabitBook();
      final h = book.create(
        name: 'Drink water',
        target: 8,
        unit: 'glasses',
        frequency: HabitFrequency.weekdays,
        today: today - 9,
      );
      book.toggleSkip(h, today - 1);
      final p = only(book);
      expect(p['days'], {'${today - 1}': -1});
      expect(p['weekdays'], [1, 2, 3, 4, 5]);
      expect(p['add'], 'Add a glass');
    });
  });

  test('one more of anything', () {
    expect(addWords('glasses'), 'Add a glass');
    expect(addWords('cups'), 'Add a cup');
    expect(addWords('berries'), 'Add a berry');
    expect(addWords('hours'), 'Add an hour');
    expect(addWords('eggs'), 'Add an egg');
    expect(addWords('pages'), 'Add a page');
    expect(addWords(''), 'Add one');
    expect(addWords('times'), 'Add one');
  });

  group('taps made outside the app', () {
    test('land once, however often they are replayed', () {
      final book = HabitBook();
      final h = book.create(name: 'Drink water', target: 8, today: today - 3);
      final raw = jsonEncode([
        {'id': h.id, 'day': today, 'amount': 1},
        {'id': h.id, 'day': today, 'amount': 2},
        {'id': 'gone', 'day': today, 'amount': 1},
        {'id': h.id, 'day': 'today'},
      ]);
      expect(applyHabitTaps(book, raw), isTrue);
      expect(h.amountOn(today), 2);
      applyHabitTaps(book, raw);
      expect(h.amountOn(today), 2);
      expect(applyHabitTaps(book, 'broken'), isFalse);
    });

    test('are read once, and undo too', () async {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today)
        ..days[today] = const HabitDay();
      SharedPreferences.setMockInitialValues({
        HabitWidget.tapsKey: jsonEncode([
          {'id': h.id, 'day': today, 'amount': 0},
        ]),
      });
      expect(await HabitWidget.drain(book), isTrue);
      expect(h.isDoneOn(today), isFalse);
      expect(await HabitWidget.drain(book), isFalse);
    });
  });

  test('reminder settings survive saving', () {
    final book = HabitBook()
      ..create(name: 'Read', remindTimes: ['21:30'], remind: true);
    book.habits.single
      ..remindAnyway = true
      ..keepReminder = true;
    expect(only(book)['keep'], isTrue);
    book.habits.single.remind = false;
    expect(only(book).containsKey('keep'), isFalse);
    book.habits.single.remind = true;
    final back = HabitBook.fromJson(
      (jsonDecode(jsonEncode(book.toJson())) as Map).cast<String, dynamic>(),
    ).habits.single;
    expect((back.remind, back.remindAnyway, back.keepReminder), (true, true, true));
  });

  group('the switch', () {
    HabitDraft? draft;

    Future<void> open(WidgetTester t, Habit habit) async {
      draft = null;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [kPalettes.first.light]),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => HabitSheet.show(
                context,
                habit: habit,
                onSave: (d) => draft = d,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    Habit habit({List<String> times = const [], bool remind = false}) => Habit(
      id: 'h',
      name: 'Read',
      createdAt: todayEpochDay() - 60,
      remindTimes: times,
      remind: remind,
    );

    testWidgets('turns on and is saved', (t) async {
      await open(t, habit(times: ['21:30']));
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Save habit'));
      await t.pumpAndSettle();
      expect((draft!.remind, draft!.time), (true, '21:30'));
      expect(draft!.remindAnyway, isFalse);
    });

    testWidgets('asks for a time when there is none', (t) async {
      await open(t, habit());
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(t.widget<Switch>(find.byType(Switch).first).value, isTrue);
    });

    testWidgets('can keep the reminder until done', (t) async {
      await open(t, habit(times: ['21:30']));
      expect(find.text('Keep until done'), findsNothing);
      await t.tap(find.text('Remind me'));
      await t.pumpAndSettle();
      await t.tap(find.text('Keep until done'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Save habit'));
      await t.pumpAndSettle();
      expect((draft!.remind, draft!.keepReminder), (true, true));
    });

    testWidgets('rests once the habit runs on its own', (t) async {
      final h = habit(times: ['21:30'], remind: true);
      final now = todayEpochDay();
      h.days.addAll({for (var d = 1; d < 60; d++) now - d: const HabitDay()});
      h.checks.addAll([
        AutomaticityCheck(now - 30, 6),
        AutomaticityCheck(now - 2, 7),
      ]);
      await open(t, h);
      expect(find.text('You do this on your own now'), findsOneWidget);
      expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(find.text('Remind me'), findsOneWidget);
      expect(t.widget<Switch>(find.byType(Switch).first).value, isTrue);
    });
  });
}
