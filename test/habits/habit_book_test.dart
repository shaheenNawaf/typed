// The behaviour Trackd kept in HabitRepository and its DAOs.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:typed/habits/goal.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/trackd_import.dart';
import 'package:typed/utils/backup.dart';

void main() {
  final today = epochDayOf(DateTime(2026, 10, 23)); // Friday

  HabitBook bookWith(Habit Function(HabitBook) make) {
    final book = HabitBook();
    make(book);
    return book;
  }

  group('check-ins', () {
    test('toggle checks a day in and out, keeping its note', () {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today - 10);
      expect(book.toggle(h, today), isTrue);
      expect(h.isDoneOn(today), isTrue);
      book.setNote(h, today, '  only 6 pages  ');
      expect(book.toggle(h, today), isFalse);
      expect(h.isDoneOn(today), isFalse);
      expect(h.days[today]?.note, 'only 6 pages');
    });

    test('a note can only sit on a day with an entry', () {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today);
      book.setNote(h, today, 'nope');
      expect(h.days, isEmpty);
    });

    test('counted habits close the day at their target', () {
      final book = HabitBook();
      final h = book.create(
        name: 'Water',
        target: 8,
        unit: 'glasses',
        today: today,
      );
      for (var i = 0; i < 7; i++) {
        expect(book.step(h, today, 1), isFalse);
      }
      expect(h.amountOn(today), 7);
      expect(book.step(h, today, 1), isTrue);
      expect(book.step(h, today, -8), isFalse);
      expect(h.days.containsKey(today), isFalse);
    });

    test('toggling a counted habit goes straight to its target', () {
      final book = HabitBook();
      final h = book.create(name: 'Water', target: 8, today: today);
      book.step(h, today, 3);
      expect(book.toggle(h, today), isTrue);
      expect(h.amountOn(today), 8);
    });

    test('a catch-up before the start moves the start back', () {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today);
      book.toggle(h, today - 5);
      expect(h.createdAt, today - 5);
    });

    test('a skipped day is a rest day for the streak', () {
      final book = HabitBook();
      final h = book.create(name: 'Run', today: today - 10);
      for (final d in [4, 3, 1, 0]) {
        book.toggle(h, today - d);
      }
      expect(book.toggleSkip(h, today - 2), isTrue);
      expect(h.isScheduledOn(today - 2), isFalse);
      expect(h.streak(today), 4);
      expect(book.toggleSkip(h, today - 2), isFalse);
      expect(h.days.containsKey(today - 2), isFalse);
    });

    test('skipping a done day un-does it', () {
      final book = HabitBook();
      final h = book.create(name: 'Run', today: today);
      book.toggle(h, today);
      book.toggleSkip(h, today);
      expect(h.isDoneOn(today), isFalse);
      expect(h.skipDays, {today});
    });

    test('rest until a fresh start skips only open scheduled days', () {
      final book = HabitBook();
      final h = book.create(
        name: 'Gym',
        frequency: HabitFrequency.weekdays,
        today: today - 30,
      );
      book.toggle(h, today);
      // Fri 23 (done) through Sun 25, restarting Monday 26.
      book.restUntil(h, today, today + 3);
      expect(
        h.skipDays,
        isEmpty,
      ); // Friday is done, the weekend isn't scheduled.
      book.restUntil(h, today + 3, today + 5);
      expect(h.skipDays, {today + 3, today + 4});
    });

    test('changing the target keeps done days done', () {
      final book = HabitBook();
      final h = book.create(name: 'Water', target: 4, today: today);
      book.toggle(h, today);
      book.step(h, today - 1, 2);
      book.setTarget(h, 8);
      expect(h.isDoneOn(today), isTrue);
      expect(h.isDoneOn(today - 1), isFalse);
    });

    test('pick days use 0 = Sunday like Trackd', () {
      final h = Habit(
        id: 'x',
        name: 'x',
        frequency: HabitFrequency.pickDays,
        customDays: [0, 5], // Sunday and Friday
        createdAt: 0,
      );
      expect(h.onSchedule(today), isTrue); // Friday
      expect(h.onSchedule(today + 1), isFalse); // Saturday
      expect(h.onSchedule(today + 2), isTrue); // Sunday
    });

    test('a comeback and a finished repair are reported after the tap', () {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today - 20);
      for (final d in [8, 7, 6, 4, 3, 2]) {
        book.toggle(h, today - d);
      }
      expect(book.momentAfterCheckIn(h, today - 4).comeback, isTrue);
      expect(book.momentAfterCheckIn(h, today - 3).repaired, today - 5);
    });
  });

  group('goals and deletes', () {
    test('a linked metric goal moves with done days and completes', () {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today);
      book.goals.add(
        Goal(
          id: 'g',
          title: '2 days',
          targetValue: 2,
          habitId: h.id,
          createdAt: today - 1,
        ),
      );
      book.toggle(h, today);
      book.toggle(h, today - 1);
      expect(book.goals.single.currentValue, 2);
      expect(book.goals.single.isCompleted, isTrue);
      book.toggle(h, today);
      expect(book.goals.single.currentValue, 1);
      expect(book.goals.single.isCompleted, isFalse);
    });

    test('delete is soft until swept, and sweeping clears goal links', () {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today);
      book.goals.add(
        Goal(id: 'g', title: 'g', habitId: h.id, createdAt: today),
      );
      book.delete(h, nowMs: 1000);
      expect(book.active, isEmpty);
      book.restore(h);
      expect(book.active, [h]);
      book.delete(h, nowMs: 1000);
      expect(book.sweepDeleted(2000), 1);
      expect(book.habits, isEmpty);
      expect(book.goals.single.habitId, isNull);
    });

    test(
      'archived habits leave active but keep their record up to the day',
      () {
        final book = HabitBook();
        final h = book.create(name: 'Read', today: today - 5);
        book.setArchived(h, true, today: today);
        expect(book.active, isEmpty);
        expect(book.archived, [h]);
        expect(h.onSchedule(today - 1), isTrue);
        expect(h.onSchedule(today), isFalse);
      },
    );
  });

  test('the book survives a JSON round trip', () {
    final book = bookWith(
      (b) => b.create(
        name: 'Water',
        target: 8,
        unit: 'glasses',
        cue: 'after lunch',
        remindTimes: ['12:30'],
        today: today,
      ),
    );
    final h = book.habits.single;
    book.step(h, today, 3);
    book.toggleSkip(h, today - 1);
    book.answerCheck(h, today, 9);
    book.setDayNote(today, 'long day');
    final again = HabitBook.fromJson(
      jsonDecode(jsonEncode(book.toJson())) as Map<String, dynamic>,
    );
    final h2 = again.habits.single;
    expect(h2.name, 'Water');
    expect(h2.goal, 8);
    expect(h2.cue, 'after lunch');
    expect(h2.remindTimes, ['12:30']);
    expect(h2.amountOn(today), 3);
    expect(h2.skipDays, {today - 1});
    expect(h2.checks.single.score, 7); // clamped
    expect(again.dayNotes[today], 'long day');
  });

  test(
    "Typed's backup carries habits and still reads files without them",
    () async {
      final book = bookWith((b) => b.create(name: 'Read', today: today));
      book.toggle(book.habits.single, today);
      final file = await Backup.exportToFile(const [], const [], book);
      final bundle = await Backup.importFromBytes(await file.readAsBytes());
      expect(bundle.habits?.habits.single.isDoneOn(today), isTrue);
      final old = await Backup.importFromBytes(
        utf8.encode('{"version":2,"notes":[],"budgets":[]}'),
      );
      expect(old.habits, isNull);
    },
  );

  group('Trackd import', () {
    final backup = jsonEncode({
      'format': 'trackd-backup',
      'schema': 14,
      'exportedAt': 0,
      'tables': {
        'habits': [
          {
            'id': 1,
            'name': 'Read 10 pages',
            'emoji': 'g:book',
            'colorHex': '#B8E986',
            'frequency': 'PICK_DAYS',
            'streak': 3,
            'sortOrder': 0,
            'customDays': '1,3,5',
            'timesPerWeek': 3,
            'remindTimes': '21:30\u001F07:00',
            'cue': 'After dinner',
            'isArchived': 0,
            'deletedAt': 0,
            'createdAt': 0,
            'archivedAt': 0,
            'target': 1,
            'unit': '',
          },
          {
            'id': 2,
            'name': 'Water',
            'emoji': '💧',
            'colorHex': '#4FC3F7',
            'frequency': 'DAILY',
            'streak': 0,
            'sortOrder': 1,
            'customDays': '',
            'timesPerWeek': 3,
            'remindTimes': '',
            'cue': '',
            'isArchived': 1,
            'deletedAt': 0,
            'createdAt': today - 30,
            'archivedAt': 0,
            'target': 8,
            'unit': 'glasses',
          },
          {
            'id': 3,
            'name': 'Gone',
            'emoji': '',
            'colorHex': '',
            'frequency': 'DAILY',
            'streak': 0,
            'sortOrder': 2,
            'customDays': '',
            'timesPerWeek': 3,
            'remindTimes': '',
            'cue': '',
            'isArchived': 0,
            'deletedAt': 123,
            'createdAt': today,
            'archivedAt': 0,
            'target': 1,
            'unit': '',
          },
        ],
        'habit_checkins': [
          {
            'habitId': 1,
            'epochDay': today - 4,
            'note': '',
            'skipped': 0,
            'amount': 1,
          },
          {
            'habitId': 1,
            'epochDay': today - 2,
            'note': 'on the train',
            'skipped': 0,
            'amount': 1,
          },
          {
            'habitId': 1,
            'epochDay': today,
            'note': '',
            'skipped': 1,
            'amount': 0,
          },
          {
            'habitId': 2,
            'epochDay': today - 1,
            'note': '',
            'skipped': 0,
            'amount': 5,
          },
          {
            'habitId': 3,
            'epochDay': today,
            'note': '',
            'skipped': 0,
            'amount': 1,
          },
        ],
        'habit_checks': [
          {'habitId': 1, 'epochDay': today - 1, 'score': 5},
        ],
        'goals': [
          {
            'id': 7,
            'title': 'Read 24 books',
            'lifeArea': 'GROWTH',
            'timeHorizon': 'YEARLY',
            'trackingType': 'METRIC',
            'targetValue': 24.0,
            'currentValue': 15.0,
            'isCompleted': 0,
            'sortOrder': 0,
            'habitId': 1,
            'createdAt': 0,
          },
          {
            'id': 8,
            'title': 'Linked to a deleted habit',
            'lifeArea': 'HEALTH',
            'timeHorizon': 'QUARTERLY',
            'trackingType': 'MILESTONE',
            'targetValue': 100.0,
            'currentValue': 0.0,
            'isCompleted': 0,
            'sortOrder': 1,
            'habitId': 3,
            'createdAt': today,
          },
        ],
        'milestones': [
          {
            'id': 1,
            'goalId': 8,
            'title': 'Book the doctor',
            'isDone': 1,
            'sortOrder': 0,
          },
        ],
        'user_profile': [],
        'focus_sessions': [],
        'day_notes': [
          {'epochDay': today - 2, 'text': 'Slept badly'},
          {'epochDay': today - 3, 'text': '   '},
        ],
      },
    });

    test('brings habits, days, checks, goals and day notes across', () {
      final book = HabitBook();
      final result = TrackdImport.importInto(
        book,
        backup,
        now: dateOfEpochDay(today),
      );
      expect(result.habits, 2);
      expect(result.goals, 2);
      expect(result.days, 4);

      final read = book.byId('trackd_h_1')!;
      expect(read.frequency, HabitFrequency.pickDays);
      expect(read.customDays, [1, 3, 5]);
      expect(read.remindTimes, ['21:30', '07:00']);
      expect(read.cue, 'After dinner');
      expect(read.icon, 'g:book');
      expect(read.createdAt, today - 4); // missing start → first check-in
      expect(read.days[today - 2]?.note, 'on the train');
      expect(read.skipDays, {today});
      expect(read.checks.single.score, 5);

      final water = book.byId('trackd_h_2')!;
      expect(water.goal, 8);
      expect(water.amountOn(today - 1), 5);
      expect(water.isDoneOn(today - 1), isFalse);
      expect(water.isArchived, isTrue);

      expect(book.byId('trackd_h_3'), isNull);
      final books = book.goals.firstWhere((g) => g.id == 'trackd_g_7');
      expect(books.habitId, 'trackd_h_1');
      expect(books.createdAt, epochDayOf(DateTime(2026, 1, 1)));
      final health = book.goals.firstWhere((g) => g.id == 'trackd_g_8');
      expect(health.habitId, isNull);
      expect(health.tracking, GoalTracking.milestone);
      expect(health.milestones.single.isDone, isTrue);
      expect(book.dayNotes, {today - 2: 'Slept badly'});
    });

    test(
      'importing twice replaces instead of doubling, and keeps Typed habits',
      () {
        final book = HabitBook();
        book.create(name: 'Typed habit', today: today);
        TrackdImport.importInto(book, backup, now: dateOfEpochDay(today));
        TrackdImport.importInto(book, backup, now: dateOfEpochDay(today));
        expect(book.habits.length, 3);
        expect(book.goals.length, 2);
      },
    );

    test('a file that is not a Trackd backup changes nothing', () {
      final book = HabitBook();
      expect(
        () => TrackdImport.importInto(book, '{"version":2}'),
        throwsA(isA<TrackdImportException>()),
      );
      expect(
        () => TrackdImport.importInto(book, 'not json'),
        throwsA(isA<TrackdImportException>()),
      );
      expect(
        () => TrackdImport.importInto(
          book,
          '{"format":"trackd-backup","schema":99,"tables":{}}',
        ),
        throwsA(isA<TrackdImportException>()),
      );
      expect(book.habits, isEmpty);
      expect(TrackdImport.looksLikeTrackd(backup), isTrue);
      expect(TrackdImport.looksLikeTrackd('{"notes":[]}'), isFalse);
    });
  });
}
