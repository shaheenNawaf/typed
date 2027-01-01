import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_storage.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/habit_page.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/widgets/habits_card.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final name in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(name), (call) async => null);
  }

  final now = DateTime(2026, 12, 11, 12, 40);
  final today = epochDayOf(now);

  Future<HabitBook> saved() => HabitStorage().load();

  Future<void> pump(
    WidgetTester tester,
    HabitBook? book, {
    String? raw,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"tasks","tab":"tasks"}',
      HabitStorage.key: ?raw,
    });
    await NoteStorage().save([
      Note(
        id: 'inbox',
        title: 'Inbox',
        content: '- [ ] Call the bank\n',
        tags: ['todo'],
        type: 'todo',
        updatedAt: now,
      ),
    ]);
    if (book != null) await HabitStorage().save(book);
    HomeScreen.clock = () => now;
    addTearDown(() => HomeScreen.clock = DateTime.now);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [kPalettes.first.light]),
        home: const HomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('with no habits there is only the way to make one', (t) async {
    await pump(t, null);
    expect(find.text('Habits'), findsNothing);
    expect(find.text('New habit'), findsOneWidget);
  });

  testWidgets('ticking, and ticking back', (t) async {
    final book = HabitBook()..create(name: 'Read', today: today - 3);
    await pump(t, book);
    expect(find.text('1 left today'), findsOneWidget);

    await t.tap(find.byType(HabitRing));
    await settle(t);
    expect(find.text('Done for today'), findsOneWidget);
    expect((await saved()).habits.single.isDoneOn(today), isTrue);

    await t.tap(find.byType(HabitRing));
    await settle(t);
    expect(find.text('1 left today'), findsOneWidget);
    expect((await saved()).habits.single.days, isEmpty);
  });

  testWidgets('a counted habit goes up by one, and a cleared count can come '
      'back', (t) async {
    final book = HabitBook();
    book.create(name: 'Drink water', target: 3, today: today).days[today] =
        const HabitDay(amount: 1);
    await pump(t, book);
    await t.tap(find.byType(HabitRing));
    await settle(t);
    expect(find.text('2 of 3 today'), findsOneWidget);
    await t.tap(find.byType(HabitRing));
    await settle(t);
    expect(find.text('3 of 3 today · 1 day'), findsOneWidget);
    await t.tap(find.byType(HabitRing));
    await settle(t);
    expect(find.text('0 of 3 today'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await settle(t);
    expect((await saved()).habits.single.amountOn(today), 3);
  });

  testWidgets('swiping a half-done count finishes it; Undo puts the half '
      'back', (t) async {
    final book = HabitBook();
    book.create(name: 'Drink water', target: 8, today: today).days[today] =
        const HabitDay(amount: 3);
    await pump(t, book);
    await t.fling(find.text('Drink water'), const Offset(200, 0), 1200);
    await settle(t);
    expect((await saved()).habits.single.amountOn(today), 8);
    await t.tap(find.text('Undo'));
    await settle(t);
    expect((await saved()).habits.single.amountOn(today), 3);
  });

  testWidgets('a new habit from its sentence', (t) async {
    await pump(t, null);
    await t.tap(find.text('New habit'));
    await settle(t);
    // Nothing to save yet: the key asks for the name instead.
    await t.tap(find.byTooltip('Add habit'));
    await settle(t);
    expect(find.byType(HabitSheet), findsOneWidget);

    final name = find.byKey(const ValueKey('habit-slot-name'));
    await t.enterText(name, 'read 10 pages');
    await t.testTextInput.receiveAction(TextInputAction.next);
    await settle(t);
    final cue = find.byKey(const ValueKey('habit-slot-cue'));
    await t.enterText(cue, 'before bed');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    expect(
      find.textContaining(
        'Before bed, I will read 10 pages at any time',
        findRichText: true,
      ),
      findsOneWidget,
    );
    await t.tap(find.text('Weekdays'));
    await settle(t);
    expect(find.text('Got it: 1 habit, on weekdays'), findsOneWidget);
    await t.tap(find.byTooltip('More'));
    await settle(t);
    await t.tap(find.byTooltip('Add habit'));
    await settle(t);

    final h = (await saved()).active.single;
    expect(h.name, 'Read 10 pages');
    expect(h.cue, 'before bed');
    expect(h.frequency, HabitFrequency.weekdays);
    expect(h.target, 2);
    expect(h.createdAt, today);
    expect(h.remindTimes, isEmpty);

    await t.tap(find.text('Undo'));
    await settle(t);
    expect((await saved()).active, isEmpty);
  });

  testWidgets('three times a week uses the one stepper', (t) async {
    await pump(t, null);
    await t.tap(find.text('New habit'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('habit-slot-name')), 'gym');
    await t.tap(find.text('3 times a week'));
    await settle(t);
    await t.tap(find.byTooltip('More'));
    await settle(t);
    await t.tap(find.byTooltip('Add habit'));
    await settle(t);
    final h = (await saved()).active.single;
    expect((h.isWeekly, h.timesPerWeek, h.target), (true, 4, 1));
  });

  testWidgets('pick days keeps at least one', (t) async {
    await pump(t, null);
    await t.tap(find.text('New habit'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('habit-slot-name')), 'gym');
    await t.tap(find.text('Pick days'));
    await settle(t);
    for (final d in [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ]) {
      await t.tap(find.bySemanticsLabel(d));
      await t.pump();
      await t.tap(find.bySemanticsLabel(d));
      await t.pump();
    }
    await t.tap(find.byTooltip('Add habit'));
    await settle(t);
    expect((await saved()).active.single.customDays, hasLength(greaterThan(0)));
  });

  testWidgets('changing a habit keeps its history and its other reminders', (
    t,
  ) async {
    final book = HabitBook();
    book
        .create(
          name: 'Drink water',
          remindTimes: ['08:00', '20:00'],
          today: today - 2,
        )
        .days
        .addAll({today - 1: const HabitDay(), today - 2: const HabitDay()});
    await pump(t, book);
    await t.tap(find.text('Drink water'));
    await settle(t);
    await t.tap(find.byTooltip('Edit habit'));
    await settle(t);
    expect(find.text('Every day at 8:00 AM'), findsOneWidget);
    await t.tap(find.byTooltip('More'));
    await settle(t);
    await t.tap(find.byTooltip('Save habit'));
    await settle(t);
    final h = (await saved()).active.single;
    expect(h.target, 2);
    expect(h.doneDays, {today - 1, today - 2});
    expect(h.remindTimes, ['08:00', '20:00']);
  });

  testWidgets('delete, and Undo', (t) async {
    final book = HabitBook()..create(name: 'Read', today: today);
    await pump(t, book);
    await t.tap(find.text('Read'));
    await settle(t);
    await t.tap(find.byTooltip('Edit habit'));
    await settle(t);
    await t.tap(find.text('Delete habit'));
    await settle(t);
    // Its page left with it.
    expect(find.byType(HabitPage), findsNothing);
    expect(find.byType(HabitRing), findsNothing);
    await t.tap(find.text('Undo'));
    await settle(t);
    expect(find.byType(HabitRing), findsOneWidget);
    expect((await saved()).active, hasLength(1));
  });

  testWidgets('a task that was a habit, and back', (t) async {
    await pump(t, null);
    await t.tap(find.text('New habit'));
    await settle(t);
    await t.enterText(
      find.byKey(const ValueKey('habit-slot-name')),
      'call mom',
    );
    await t.pump();
    await t.tap(find.text('Task'));
    await settle(t);
    expect(find.byType(TypeSheet), findsOneWidget);
    expect(find.byTooltip('Add task'), findsWidgets);
    await t.tap(find.text('Habit'));
    await settle(t);
    expect(find.byType(HabitSheet), findsOneWidget);
    expect(
      find.textContaining('I will call mom', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('habits that cannot be read are never written over', (t) async {
    await pump(t, null, raw: '{broken');
    expect(find.text('New habit'), findsNothing);
    expect(find.textContaining('couldn’t be read'), findsOneWidget);
    expect(find.text('Call the bank'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(HabitStorage.key), '{broken');
  });

  testWidgets('fits a narrow phone at large text', (t) async {
    final book = HabitBook();
    book.create(name: 'Stretch for five whole minutes', cue: 'on waking up');
    book.create(name: 'Drink water', target: 8, unit: 'glasses', today: today);
    await pump(t, book, size: const Size(320, 640), text: 1.6);
    expect(t.takeException(), isNull);
    await t.drag(find.byType(HabitsCard), const Offset(0, -150));
    await settle(t);
    await t.tap(find.text('Drink water'));
    await settle(t);
    expect(t.takeException(), isNull);
    await t.tap(find.byTooltip('Edit habit'));
    await settle(t);
    await t.ensureVisible(find.text('Pick days'));
    await t.tap(find.text('Pick days'));
    await settle(t);
    expect(t.takeException(), isNull);
  });

  test('the book survives JSON', () {
    final b = HabitBook()..create(name: 'Read', cue: 'dinner', today: today);
    final back = HabitBook.fromJson(
      jsonDecode(jsonEncode(b.toJson())) as Map<String, dynamic>,
    );
    expect(back.active.single.cue, 'dinner');
  });
}
