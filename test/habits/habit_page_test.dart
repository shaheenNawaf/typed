import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/habits/automaticity_math.dart';
import 'package:typed/habits/goal.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_storage.dart';
import 'package:typed/habits/habit_words.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/habit_page.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/note_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final name in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(name), (call) async => null);
  }

  // A Friday.
  final now = DateTime(2026, 12, 11, 12, 40);
  final today = epochDayOf(now);

  Map<int, HabitDay> days(int from, {Set<int> missed = const {}}) => {
    for (var d = from; d > 0; d--)
      if (!missed.contains(d)) today - d: const HabitDay(),
  };

  Future<Habit> saved() async => (await HabitStorage().load()).habits.single;

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> pump(
    WidgetTester t,
    HabitBook book, {
    String tasks = '',
    Size size = const Size(390, 1600),
    double text = 1,
    bool tasksTab = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      if (tasksTab) 'shell_state_v1': '{"filter":"tasks","tab":"tasks"}',
    });
    await NoteStorage().save([
      if (tasks.isNotEmpty)
        Note(
          id: 'inbox',
          title: 'Inbox',
          content: tasks,
          tags: ['todo'],
          type: 'todo',
          updatedAt: now,
        ),
    ]);
    await HabitStorage().save(book);
    HomeScreen.clock = () => now;
    addTearDown(() => HomeScreen.clock = DateTime.now);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [kPalettes.first.light]),
        home: const HomeScreen(),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> open(WidgetTester t, String name) async {
    await t.ensureVisible(find.text(name));
    await t.pump();
    await t.tap(find.text(name));
    await settle(t);
    expect(find.byType(HabitPage), findsOneWidget);
  }

  group('on Home', () {
    testWidgets('a habit sits at its time, and its section leaves with it', (
      t,
    ) async {
      final book = HabitBook();
      book
          .create(
            name: 'Read',
            cue: 'dinner',
            remindTimes: ['21:30'],
            today: today - 3,
          )
          .days
          .addAll(days(3));
      await pump(t, book);
      expect(find.text('Evening'), findsOneWidget);
      expect(
        find.text('9:30 PM · after dinner · 3-day streak'),
        findsOneWidget,
      );
      expect(find.text('Free until 9:30 PM'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Complete Read'));
      await t.pump();
      expect(find.text('Read'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1300));
      await settle(t);
      expect(find.text('Evening'), findsNothing);
      expect(find.text('Nothing else today'), findsOneWidget);
      expect((await saved()).isDoneOn(today), isTrue);

      await t.tap(find.text('Undo'));
      await settle(t);
      expect(find.text('Evening'), findsOneWidget);
      expect((await saved()).isDoneOn(today), isFalse);
    });

    testWidgets('a counted habit adds one at a time', (t) async {
      final book = HabitBook()
        ..create(name: 'Water', target: 2, unit: 'glasses', today: today);
      await pump(t, book, tasks: '- [ ] Buy eggs — Fri, Dec 11\n');
      expect(find.text('0 of 2 glasses'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Add one to Water, 0 of 2'));
      await settle(t);
      expect(find.text('1 of 2 glasses'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Add one to Water, 1 of 2'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1300));
      await settle(t);
      // A task is still open, so the part stays with its done line.
      expect(find.text('1 done · Water'), findsOneWidget);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect((await saved()).amountOn(today), 1);
    });

    testWidgets('days a week and rested habits are not asked for', (t) async {
      final book = HabitBook();
      book.create(name: 'Gym', frequency: HabitFrequency.xPerWeek);
      final read = book.create(name: 'Read', today: today - 1);
      book.toggleSkip(read, today);
      await pump(t, book);
      expect(find.text('Gym'), findsNothing);
      expect(find.text('Read'), findsNothing);
    });

    testWidgets('the day that repairs a miss says so', (t) async {
      final book = HabitBook();
      book
          .create(name: 'Stretch', today: today - 6)
          .days
          .addAll(days(6, missed: {2}));
      await pump(t, book);
      await t.tap(find.bySemanticsLabel('Complete Stretch'));
      await t.pump(const Duration(milliseconds: 100));
      expect(
        find.text('Streak repaired · Wednesday made up', findRichText: true),
        findsOneWidget,
      );
      await t.pump(const Duration(milliseconds: 1300));
      await settle(t);
    });
  });

  group('the page', () {
    testWidgets('shows the plan, the numbers and the goal', (t) async {
      final book = HabitBook();
      final h = book.create(
        name: 'Read 10 pages',
        cue: 'dinner',
        remindTimes: ['21:30'],
        today: today - 12,
      )..days.addAll(days(12, missed: {6, 7}));
      book.goals.add(
        Goal(
          id: 'g',
          title: 'Read 24 books',
          horizon: TimeHorizon.yearly,
          targetValue: 24,
          currentValue: 15,
          habitId: h.id,
          createdAt: epochDayOf(DateTime(2026, 1, 1)),
        ),
      );
      await pump(t, book);
      await open(t, 'Read 10 pages');
      expect(
        find.text(
          'After dinner, I will read 10 pages at 9:30 PM, every day.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('5'), findsNWidgets(2));
      // 8 of the 10 days of December before today.
      expect(find.text('80%'), findsOneWidget);
      expect(
        find.text(
          '15 of 24 · 8 behind pace · 20 days left',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Home'));
      await settle(t);
      expect(find.byType(HabitPage), findsNothing);
    });

    testWidgets('done and rest for today', (t) async {
      await pump(t, HabitBook()..create(name: 'Read', today: today - 2));
      await open(t, 'Read');
      await t.tap(find.text('Rest today'));
      await settle(t);
      expect((await saved()).days[today]!.skipped, isTrue);
      await t.tap(find.text('Done today'));
      await settle(t);
      expect((await saved()).isDoneOn(today), isTrue);
      expect(find.text('Rest today'), findsNothing);
      await t.tap(find.text('Done for today'));
      await settle(t);
      expect((await saved()).days, isEmpty);
    });

    testWidgets('a past day is put right, with a note', (t) async {
      final book = HabitBook();
      book
          .create(name: 'Read', today: today - 4)
          .days
          .addAll(days(4, missed: {1}));
      await pump(t, book);
      await open(t, 'Read');
      await t.tap(find.bySemanticsLabel('Thu, Dec 10, missed'));
      await settle(t);
      expect(find.text('Thursday, Dec 10'), findsOneWidget);
      // Nowhere to keep a line yet.
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.text('Done').last);
      await settle(t);
      await t.enterText(find.byType(TextField), 'Only 6 pages');
      await t.tapAt(const Offset(200, 20));
      await settle(t);
      final day = (await saved()).days[today - 1]!;
      expect(day.note, 'Only 6 pages');
      expect((await saved()).isDoneOn(today - 1), isTrue);
      expect(find.text('Only 6 pages'), findsOneWidget);
      expect(find.bySemanticsLabel('Thu, Dec 10, done'), findsOneWidget);
    });

    const q = 'Do you do this without having to remember?';

    testWidgets('the question waits for Done, leaves once answered, and Undo '
        'asks again', (t) async {
      final book = HabitBook();
      book.create(name: 'Read', today: today - 15).days.addAll(days(15));
      await pump(t, book, size: const Size(390, 800));
      await open(t, 'Read');
      expect(find.text(q), findsNothing);
      await t.tap(find.text('Done today'));
      await t.pump();
      expect(find.text(q), findsNothing);
      await settle(t);
      // At the bottom, in the middle.
      final card = t.getRect(find.text('Completely'));
      expect(card.bottom, inInclusiveRange(740, 800));
      await t.tap(find.bySemanticsLabel('5 of 7'));
      await settle(t);
      expect(find.text(q), findsNothing);
      expect((await saved()).checks.single.score, 5);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect(find.text(q), findsOneWidget);
    });

    testWidgets('the X puts the question off until tomorrow', (t) async {
      final book = HabitBook();
      book.create(name: 'Read', today: today - 15).days.addAll({
        ...days(15),
        today: const HabitDay(),
      });
      await pump(t, book, tasksTab: true);
      await open(t, 'Read');
      expect(find.text(q), findsOneWidget);
      await t.tap(find.byTooltip('Not now'));
      await settle(t);
      expect(find.text(q), findsNothing);
      final h = await saved();
      expect(h.checks, isEmpty);
      expect(h.isCheckDue(today), isFalse);
      expect(h.isCheckDue(today + 1), isTrue);
    });

    testWidgets('the question fits a narrow phone, clear of the last line', (
      t,
    ) async {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today - 15);
      h.days.addAll(days(15));
      h.days[today - 1] = const HabitDay(note: 'The last line');
      await pump(t, book, size: const Size(320, 640), text: 1.6);
      await open(t, 'Read');
      await t.tap(find.text('Done today'));
      await settle(t);
      expect(t.takeException(), isNull);
      await t.dragFrom(const Offset(160, 100), const Offset(0, -2000));
      await settle(t);
      expect(
        t.getRect(find.text('The last line')).bottom,
        lessThan(t.getRect(find.text(q)).top),
      );
    });

    testWidgets('past the first weeks it shows six months', (t) async {
      final book = HabitBook();
      final h = book.create(name: 'Read', today: today - 200)
        ..days.addAll(days(200, missed: {3, 50, 51}));
      h.checks.add(AutomaticityCheck(today - 1, 6));
      await pump(t, book);
      await open(t, 'Read');
      expect(find.text('Last six months'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('fits a narrow phone at large text', (t) async {
      final book = HabitBook();
      final h = book.create(
        name: 'Stretch for five whole minutes',
        cue: 'on waking up',
        target: 8,
        unit: 'rounds',
        today: today - 20,
      );
      h.days.addAll({
        for (var d = 1; d <= 20; d++)
          today - d: HabitDay(amount: 8, note: d < 8 ? 'Line $d' : ''),
      });
      await pump(t, book, size: const Size(320, 640), text: 1.6);
      await open(t, h.name);
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(
        find.text('All 7 notes'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(HabitPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.tap(find.text('All 7 notes'));
      await settle(t);
      await t.scrollUntilVisible(
        find.text('Line 7'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(HabitPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(t.takeException(), isNull);
    });
  });

  test('the month counts today only once it is done', () {
    final h = HabitBook().create(name: 'Read', today: today - 3)
      ..days.addAll(days(3, missed: {2}));
    expect(monthScore(h, today), (done: 2, due: 3));
    h.days[today] = const HabitDay();
    expect(monthScore(h, today), (done: 3, due: 4));
  });

  test('clearing a day keeps its note and gives a goal its day back', () {
    final book = HabitBook();
    final h = book.create(name: 'Read', today: today);
    final g = Goal(id: 'g', title: 'x', habitId: h.id, createdAt: today);
    book.goals.add(g);
    book.markDone(h, today);
    book.setNote(h, today, 'late');
    expect(g.currentValue, 1);
    book.clearDay(h, today);
    expect(g.currentValue, 0);
    expect(h.days[today]!.note, 'late');
    expect(h.isDoneOn(today), isFalse);
  });
}
