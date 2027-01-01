import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/widgets/home_modules.dart' show HomeWeekStrip;
import 'package:typed/voice/when_parser.dart';

/// A day as a task line writes it ("Sat, Nov 7"), [addDays] from today.
String dayLabel([int addDays = 0]) {
  final n = DateTime.now();
  return SpokenWhen(DateTime(n.year, n.month, n.day + addDays)).label;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Midday: time-of-day features (evening prompt, greeting) stay fixed.
  setUp(() {
    final today = DateTime.now();
    HomeScreen.clock =
        () => DateTime(today.year, today.month, today.day, 12);
  });
  tearDown(() => HomeScreen.clock = DateTime.now);
  for (final ch in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
  }

  Future<void> pumpHome(WidgetTester tester, List<Note> notes) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'dock_swipe_hint_seen_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save(notes);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
      ),
      home: const HomeScreen(),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Note list(String content) => Note(
        id: 'l',
        title: 'Errands',
        content: content,
        tags: const ['todo'],
        type: 'todo',
      );

  testWidgets('the day sits in sections: overdue and undated under Anytime',
      (tester) async {
    await pumpHome(tester, [
      list('- [ ] a — ${dayLabel()}\n- [ ] b\n- [ ] c — ${dayLabel(-1)}\n'),
    ]);
    expect(find.text('Anytime'), findsOneWidget);
    expect(find.text('Due yesterday · Errands'), findsOneWidget);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    expect(find.text('c'), findsOneWidget);
  });

  testWidgets('a ticked task stays a beat, then joins the done line',
      (tester) async {
    await pumpHome(tester, [
      list('- [ ] only one — ${dayLabel()}\n- [ ] other — ${dayLabel()}\n'),
    ]);

    await tester.tap(find.bySemanticsLabel('Complete only one'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Still on screen, ticked, before it tidies away.
    expect(find.text('only one'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('1 done · only one'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('home_done_today_v1'), contains('only one'));
  });

  testWidgets('Undo right after a tick brings the task back for good',
      (tester) async {
    await pumpHome(tester, [list('- [ ] only one — ${dayLabel()}\n')]);
    await tester.tap(find.bySemanticsLabel('Complete only one'));
    // Still tidying away: the row leaves 1.2 s after the tick.
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tap(find.text('Undo'));
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final row = find.ancestor(
      of: find.text('only one'),
      matching: find.byType(SizeTransition),
    );
    expect(tester.getSize(row.first).height, 54);
    expect(find.bySemanticsLabel('Complete only one'), findsOneWidget);
  });

  testWidgets('a tick with reduced motion lays out cleanly', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpHome(tester, [
      list('- [ ] first — ${dayLabel()}\n- [ ] second — ${dayLabel()}\n'),
    ]);
    await tester.tap(find.bySemanticsLabel('Complete first'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('1 done · first'), findsOneWidget);
  });

  testWidgets('the next timed task is the Up next card, with a countdown',
      (tester) async {
    final now = DateTime.now();
    final at3 = SpokenWhen(DateTime(now.year, now.month, now.day), hour: 15);
    await pumpHome(tester, [list('- [ ] Call Ate Joy — ${at3.label}\n')]);
    expect(find.text('Up next'), findsOneWidget);
    expect(find.text('Free until 3:00 PM'), findsOneWidget);
    expect(find.textContaining('in 3 h'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Up next'), findsNothing);
    expect(find.textContaining('Done: Call Ate Joy'), findsOneWidget);
  });

  testWidgets('evening with nothing open offers to set up tomorrow',
      (tester) async {
    final today = DateTime.now();
    HomeScreen.clock =
        () => DateTime(today.year, today.month, today.day, 20);
    await pumpHome(tester, [list('- [x] done already\n')]);

    expect(find.textContaining('Tomorrow ·'), findsOneWidget);
    expect(find.text('Up next'), findsNothing);
    expect(find.textContaining('still open'), findsNothing);
    final field =
        find.widgetWithText(TextField, 'Add something for tomorrow');
    await tester.enterText(field, 'Water the plants');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Dated for tomorrow in the Inbox, so it's listed under Tomorrow.
    expect(find.textContaining('Added to tomorrow'), findsOneWidget);
    expect(find.text('Water the plants'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    final saved = await tester.runAsync(() => NoteStorage().loadResult());
    final inbox = saved!.items.singleWhere((n) => n.title == 'Inbox');
    expect(inbox.content, '- [ ] Water the plants — ${dayLabel(1)}\n');
  });

  testWidgets('in the evening, what today left moves to tomorrow',
      (tester) async {
    final today = DateTime.now();
    HomeScreen.clock =
        () => DateTime(today.year, today.month, today.day, 20);
    await pumpHome(tester, [list('- [ ] still open — ${dayLabel()}\n')]);
    // The timeline stays; one line under it offers the move.
    expect(find.text('Anytime'), findsOneWidget);
    expect(find.text('1 still open'), findsOneWidget);
    expect(find.text('Nothing else today'), findsOneWidget);

    await tester.ensureVisible(find.text('Move to tomorrow'));
    await tester.drag(find.text('Move to tomorrow'), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Move to tomorrow'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1 still open'), findsNothing);
    expect(find.textContaining('Moved to tomorrow'), findsOneWidget);
    // Now it's tomorrow's.
    expect(find.text('still open'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    final saved = await tester.runAsync(() => NoteStorage().loadResult());
    expect(saved!.items.single.content, '- [ ] still open — ${dayLabel(1)}\n');
  });

  testWidgets('Leave it puts the leftovers away for the night',
      (tester) async {
    final today = DateTime.now();
    HomeScreen.clock =
        () => DateTime(today.year, today.month, today.day, 20);
    await pumpHome(tester, [list('- [ ] still open — ${dayLabel()}\n')]);
    await tester.ensureVisible(find.text('Leave it'));
    await tester.drag(find.text('Leave it'), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Leave it'));
    await tester.pump();
    expect(find.text('1 still open'), findsNothing);
    // The task itself stays on the timeline.
    expect(find.text('still open'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('leftover_dismissed_day_v1'), isNotNull);
  });

  testWidgets('something timed later tonight keeps Today on top',
      (tester) async {
    final now = DateTime.now();
    HomeScreen.clock = () => DateTime(now.year, now.month, now.day, 20);
    final tonight =
        SpokenWhen(DateTime(now.year, now.month, now.day), hour: 21).label;
    await pumpHome(tester, [list('- [ ] Call Lola — $tonight\n')]);
    expect(find.text('Up next'), findsOneWidget);
    expect(find.text('Call Lola'), findsOneWidget);
    expect(find.textContaining('Tomorrow ·'), findsOneWidget);
    // Still ahead tonight: nothing to move yet.
    expect(find.textContaining('still open'), findsNothing);
  });

  testWidgets('a timed task past its end says Missed, any time of day',
      (tester) async {
    final n = DateTime.now();
    HomeScreen.clock = () => DateTime(n.year, n.month, n.day, 15);
    final at2 = SpokenWhen(
      DateTime(n.year, n.month, n.day),
      hour: 14,
      minute: 0,
      minutes: 30,
    ).label;
    final at5 = SpokenWhen(DateTime(n.year, n.month, n.day), hour: 17).label;
    await pumpHome(tester, [
      list('- [ ] Call the dentist — $at2\n- [ ] Pick up Mia — $at5\n'),
    ]);
    expect(find.text('Missed · 2:00 – 2:30 PM'), findsOneWidget);
    // Still ahead: the Up next card, not Missed.
    expect(find.text('Up next'), findsOneWidget);
    expect(find.text('Pick up Mia'), findsOneWidget);
  });

  testWidgets('on Monday, last week is looked back on until hidden',
      (tester) async {
    final n = DateTime.now();
    final monday = DateTime(n.year, n.month, n.day - (n.weekday - 1), 10);
    HomeScreen.clock = () => monday;
    final lastWeek = monday.subtract(const Duration(days: 5));
    await pumpHome(tester, [
      Note(
        id: 'w',
        title: 'Written last week',
        content: 'words',
        tags: const [],
        createdAt: lastWeek,
        updatedAt: lastWeek,
      ),
      Note(
        id: 'v',
        title: 'Supplier call',
        content: 'They deliver by the 20th.',
        tags: const ['voice'],
        createdAt: lastWeek,
        updatedAt: lastWeek,
      ),
    ]);
    expect(find.text('Last week'), findsOneWidget);
    expect(
      find.textContaining('Wednesday was', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('2 notes', findRichText: true), findsOneWidget);
    // Nothing spent and no habits: no cards for them, so nothing to swipe.
    expect(find.byType(PageView), findsNothing);

    await tester.tap(find.byTooltip('Hide until next week'));
    await tester.pump();
    expect(find.text('Last week'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('recap_hidden_v1'), isNotNull);
  });

  testWidgets('finished tasks are logged by day for the recap',
      (tester) async {
    await pumpHome(tester, [list('- [ ] one — ${dayLabel()}\n')]);
    await tester.tap(find.bySemanticsLabel('Complete one'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('done_log_v1'), contains(':1'));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  SpokenWhen at(int hour, {int minute = 0, int? minutes}) {
    final n = DateTime.now();
    return SpokenWhen(
      DateTime(n.year, n.month, n.day),
      hour: hour,
      minute: minute,
      minutes: minutes,
    );
  }

  testWidgets('rows show their range, and an hour or more apart is "free"',
      (tester) async {
    await pumpHome(tester, [
      list(
        '- [ ] Stand-up — ${at(13).label}\n'
        '- [ ] Call the dentist — ${at(14, minutes: 30).label}\n'
        '- [ ] Fix the sink — ${at(16, minute: 30).label}\n',
      ),
    ]);
    expect(find.text('2:00 – 2:30 PM'), findsOneWidget);
    expect(find.text('2 h free'), findsOneWidget);
    // The task's own icon sits in its capsule.
    expect(find.byIcon(Icons.medical_services_outlined), findsOneWidget);
  });

  testWidgets('subtasks fold under their task and tick on their own',
      (tester) async {
    await pumpHome(tester, [
      list(
        '- [ ] Stand-up — ${at(13).label}\n'
        '- [ ] Pick up Mia — ${at(16).label}\n'
        '  - [ ] Bring her water bottle\n'
        '  - [ ] Ask about the recital fee\n',
      ),
    ]);
    // Not tasks of their own; folded until asked for.
    expect(find.text(' · 2 subtasks'), findsOneWidget);
    expect(find.text('Bring her water bottle'), findsNothing);

    await tester.ensureVisible(find.text('Pick up Mia'));
    await tester.drag(find.text('Pick up Mia'), const Offset(0, -200));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('2 subtasks, show'));
    await settle(tester);
    expect(find.text('Bring her water bottle'), findsOneWidget);

    await tester.tap(find.text('Bring her water bottle'));
    await settle(tester);
    final text = tester.widget<Text>(find.text('Bring her water bottle'));
    expect(text.style?.decoration, TextDecoration.lineThrough);
    // The parent stays open.
    expect(find.text('Pick up Mia'), findsOneWidget);
  });

  testWidgets('today\'s spending hangs under the now line', (tester) async {
    final now = DateTime.now();
    await pumpHome(tester, [
      list('- [ ] Stand-up — ${at(15).label}\n'),
      Note(
        id: 'f',
        title: 'December',
        content: '',
        tags: const ['finance'],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          MoneyEntry(
            id: 'm1',
            amount: 16000,
            category: 'food',
            note: 'Coffee',
            date: DateTime(now.year, now.month, now.day, 9),
            type: 'expense',
          ),
          MoneyEntry(
            id: 'm2',
            amount: 27000,
            category: 'food',
            note: 'Lunch',
            date: DateTime(now.year, now.month, now.day, 11),
            type: 'expense',
          ),
        ],
      ),
    ]);
    expect(find.text('₱430 spent · Coffee, Lunch'), findsOneWidget);
    await tester.tap(find.text('₱430 spent · Coffee, Lunch'));
    await settle(tester);
    expect(find.text('Coffee ₱160 · Lunch ₱270'), findsOneWidget);
  });

  testWidgets('a finished part says Done, then leaves; ⋯ folds the week away',
      (tester) async {
    await pumpHome(tester, [list('- [ ] water plants\n- [ ] x — ${dayLabel()}\n')]);
    expect(find.byType(HomeWeekStrip), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Fold the week'));
    await settle(tester);
    expect(find.byType(HomeWeekStrip), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('home_week_open_v1'), isFalse);

    await tester.tap(find.bySemanticsLabel('Complete water plants'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    await settle(tester);
    expect(find.text('1 done · water plants'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Complete x'));
    await tester.pump();
    expect(find.text('Done'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await settle(tester);
    expect(find.text('Anytime'), findsNothing);
    expect(find.textContaining('2 done · '), findsNothing);
  });
}
