import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/habits/goal.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_storage.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/habit_page.dart';
import 'package:typed/screens/habits_overview.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/widgets/page_back.dart';
import 'package:typed/widgets/goal_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final name in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(name), (call) async => null);
  }

  final friday = DateTime(2026, 12, 11, 12, 40);
  final today = epochDayOf(friday);

  Future<HabitBook> saved() => HabitStorage().load();

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> pump(
    WidgetTester t,
    HabitBook book, {
    DateTime? at,
    String tab = 'tasks',
    List<Note> notes = const [],
    Size size = const Size(390, 1700),
    double text = 1,
    bool dark = false,
  }) async {
    final now = at ?? friday;
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"$tab","tab":"$tab"}',
    });
    await NoteStorage().save(notes);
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
        theme: ThemeData(
          brightness: dark ? Brightness.dark : Brightness.light,
          extensions: [dark ? kPalettes.first.dark : kPalettes.first.light],
        ),
        home: const HomeScreen(),
      ),
    );
    await settle(t);
  }

  Habit read(HabitBook book) => book.create(
    name: 'Read 10 pages',
    today: today - 12,
  )..days.addAll({for (var d = 12; d > 0; d--) today - d: const HabitDay()});

  Future<void> openOverview(WidgetTester t) async {
    await t.tap(find.text('Habits'));
    await settle(t);
    expect(find.byType(HabitsOverview), findsOneWidget);
  }

  // Titles keep some words together with no-break spaces.
  Finder rich(String text) => find.byWidgetPredicate(
    (w) =>
        w is RichText && w.text.toPlainText().replaceAll('\u00A0', ' ') == text,
  );

  group('the overview', () {
    testWidgets('the month, the news, the habits, and into one', (t) async {
      final book = HabitBook();
      read(book);
      book
              .create(
                name: 'Gym',
                frequency: HabitFrequency.xPerWeek,
                today: today - 9,
              )
              .days[today - 2] =
          const HabitDay();
      await pump(t, book);
      await openOverview(t);
      expect(find.text('100%'), findsOneWidget);
      expect(rich('12 day streak, your best yet. Well done!'), findsOneWidget);
      expect(find.text('December'), findsOneWidget);
      expect(find.text('10 of 10'), findsOneWidget);
      expect(find.text('1 day'), findsOneWidget);
      // No goals, so no label for them; only the way to make one.
      expect(find.text('Goals'), findsNothing);
      await t.tap(find.text('Read 10 pages'));
      await settle(t);
      expect(find.byType(HabitPage), findsOneWidget);
      await t.tap(find.text('Done today'));
      await settle(t);
      await t.tap(find.byType(PageBack));
      await settle(t);
      expect(find.text('11 of 11'), findsOneWidget);
    });

    testWidgets('a goal counted by hand goes up by its step, and back', (
      t,
    ) async {
      final book = HabitBook();
      read(book);
      book.addGoal(
        Goal(
          id: 'g',
          title: 'Read 24 books',
          verb: 'Read',
          unit: 'books',
          targetValue: 24,
          currentValue: 15,
          step: 2,
          due: today + 20,
          createdAt: today - 300,
        ),
      );
      await pump(t, book);
      await openOverview(t);
      await t.tap(find.byTooltip('Add 2 to Read 24 books'));
      await settle(t);
      expect((await saved()).goals.single.currentValue, 17);
      expect(find.text('Added 2 to Read 24 books'), findsOneWidget);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect((await saved()).goals.single.currentValue, 15);
    });
  });

  group('the goal sheet', () {
    Future<void> type(WidgetTester t, String slot, String text) async {
      await t.enterText(find.byKey(ValueKey('goal-slot-$slot')), text);
      await t.testTextInput.receiveAction(TextInputAction.next);
      await settle(t);
    }

    testWidgets('by hand: the sentence asks for what is missing', (t) async {
      final book = HabitBook();
      read(book);
      await pump(t, book);
      await openOverview(t);
      await t.tap(find.text('New goal'));
      await settle(t);
      expect(rich('Read 24 books by Mar 31.'), findsOneWidget);
      await t.tap(find.byTooltip('Add goal'));
      await settle(t);
      await type(t, 'verb', 'finish');
      await type(t, 'amount', '12');
      await type(t, 'unit', 'courses');
      await t.tap(find.text('Jun 30'));
      await settle(t);
      await t.tap(find.bySemanticsLabel('Lime colour'));
      await settle(t);
      await t.tap(find.byTooltip('Add goal'));
      await settle(t);
      final g = (await saved()).goals.single;
      expect(g.title, 'Finish 12 courses');
      expect(g.habitId, isNull);
      expect(g.color, 'lime');
      expect(g.dueDate, DateTime(2027, 6, 30));
      expect(find.byType(GoalCard), findsOneWidget);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect((await saved()).goals, isEmpty);
    });

    testWidgets('by a habit: its name fills in the words and the amount', (
      t,
    ) async {
      final book = HabitBook();
      read(book);
      await pump(t, book);
      await openOverview(t);
      await t.tap(find.text('New goal'));
      await settle(t);
      await t.tap(find.text('When I do a habit'));
      await settle(t);
      expect(find.text('Each day done adds'), findsOneWidget);
      // The habit brings its own colour.
      expect(find.text('Color'), findsNothing);
      await t.tap(find.byTooltip('Add goal'));
      await settle(t);
      await type(t, 'amount', '2000');
      await t.tap(find.byTooltip('More'));
      await settle(t);
      await t.tap(find.byTooltip('Add goal'));
      await settle(t);
      final g = (await saved()).goals.single;
      expect(g.title, 'Read 2,000 pages');
      expect(g.step, 11);
      expect(g.habitId, book.habits.single.id);
      expect(rich('0 of 2,000 · on pace · 110 days left'), findsOneWidget);
    });

    testWidgets('ten pages a night never become ten books', (t) async {
      final book = HabitBook();
      read(book);
      await pump(t, book);
      await openOverview(t);
      await t.tap(find.text('New goal'));
      await settle(t);
      await t.tap(find.byTooltip('Add goal'));
      await settle(t);
      await type(t, 'verb', 'read');
      await type(t, 'amount', '24');
      await type(t, 'unit', 'books');
      await t.tap(find.text('When I do a habit'));
      await settle(t);
      await t.tap(find.byTooltip('Add goal'));
      await settle(t);
      expect((await saved()).goals.single.step, 1);
    });

    testWidgets('changing one: how it counts, how far, and deleting', (
      t,
    ) async {
      final book = HabitBook();
      final h = read(book);
      book.goals.add(
        Goal(
          id: 'g',
          title: 'Read 24 books this year',
          horizon: TimeHorizon.yearly,
          targetValue: 24,
          currentValue: 15,
          habitId: h.id,
          createdAt: epochDayOf(DateTime(2026)),
        ),
      );
      await pump(t, book);
      await openOverview(t);
      await t.tap(find.text('Read 24 books this year'));
      await settle(t);
      expect(rich('Read 24 books by Dec 31.'), findsOneWidget);
      await t.tap(find.text('I add it myself'));
      await settle(t);
      await t.tap(find.byTooltip('Less').last);
      await settle(t);
      await t.tap(find.byTooltip('Save goal'));
      await settle(t);
      var g = (await saved()).goals.single;
      expect((g.title, g.habitId, g.currentValue), ('Read 24 books', null, 14));

      await t.tap(find.text('Read 24 books'));
      await settle(t);
      await t.tap(find.text('Delete goal'));
      await settle(t);
      expect((await saved()).goals, isEmpty);
      await t.tap(find.text('Undo'));
      await settle(t);
      g = (await saved()).goals.single;
      expect(g.currentValue, 14);
    });

    testWidgets('a goal of steps opens its steps', (t) async {
      final book = HabitBook();
      read(book);
      book.goals.add(
        Goal(
          id: 'g',
          title: 'Get fit',
          tracking: GoalTracking.milestone,
          createdAt: today,
          milestones: [
            Milestone(id: 'a', title: 'Join a gym'),
            Milestone(id: 'b', title: 'Go twice', sortOrder: 1),
          ],
        ),
      );
      await pump(t, book);
      await openOverview(t);
      await t.tap(find.text('Get fit'));
      await settle(t);
      await t.tap(find.text('Join a gym'));
      await t.tap(find.text('Go twice'));
      await settle(t);
      expect((await saved()).goals.single.isCompleted, isTrue);
    });
  });

  group('Monday', () {
    final monday = DateTime(2026, 12, 14, 9);
    List<Note> notes() => [
      Note(
        id: 'n',
        title: 'Written',
        content: 'words',
        tags: const [],
        createdAt: DateTime(2026, 12, 8),
      ),
      Note(
        id: 'fin',
        title: 'Money',
        content: '',
        tags: const ['finance'],
        type: 'expense',
        currency: 'PHP',
        createdAt: DateTime(2026, 12, 1),
        amounts: [
          MoneyEntry(
            id: 'e',
            amount: 145000,
            category: 'Food',
            date: DateTime(2026, 12, 10, 12),
            type: 'expense',
          ),
        ],
      ),
    ];
    HabitBook week() {
      final book = HabitBook();
      read(
        book,
      ).days.addAll({for (var d = 0; d < 3; d++) today + d: const HabitDay()});
      return book;
    }

    testWidgets('three cards to swipe', (t) async {
      await pump(t, week(), at: monday, tab: 'home', notes: notes());
      expect(rich('Tuesday was your biggest day.'), findsOneWidget);
      expect(rich('7 habits'), findsOneWidget);
      await t.drag(find.byType(PageView), const Offset(-300, 0));
      await settle(t);
      expect(rich('Read 10 pages, every single day.'), findsOneWidget);
      await t.drag(find.byType(PageView), const Offset(-300, 0));
      await settle(t);
      expect(rich('₱1,450 spent, all on Thursday.'), findsOneWidget);
      expect(rich('₱200 a block'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    testWidgets('large text fits everywhere, ${dark ? 'dark' : 'light'}', (
      t,
    ) async {
      final book = HabitBook();
      read(book);
      book
        ..create(name: 'Drink water', target: 8, unit: 'glasses', today: today)
        ..addGoal(
          Goal(
            id: 'g',
            title: 'Read 24 books',
            verb: 'Read',
            unit: 'books',
            targetValue: 24,
            due: today + 20,
            createdAt: today - 30,
          ),
        );
      await pump(t, book, size: const Size(320, 2400), text: 2, dark: dark);
      await openOverview(t);
      await t.scrollUntilVisible(
        find.text('New goal'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(HabitsOverview),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await settle(t);
      await t.tap(find.text('New goal'));
      await settle(t);
      await t.tap(find.text('When I do a habit'));
      await settle(t);
      expect(t.takeException(), isNull);

      final monday = DateTime(2026, 12, 14, 9);
      await t.pumpWidget(const SizedBox());
      await pump(
        t,
        book,
        at: monday,
        tab: 'home',
        size: const Size(320, 2400),
        text: 2,
        dark: dark,
      );
      expect(find.text('Last week'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
