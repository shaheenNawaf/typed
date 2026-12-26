// End-to-end: the real app (MainApp, real theme and fonts, real plugins)
// built for the web and driven in Chrome at phone size through the locked
// identity's main flows. Preferences are in memory, so no real notes are
// touched. Needs a chromedriver matching Chrome running on port 4444:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/app_flow_test.dart -d chrome

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/main.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/theme_controller.dart';
import 'package:typed/utils/date_format.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/voice/transcriber.dart';

/// Speech without a microphone: the test says the words.
class _Voice implements Transcriber {
  void Function(String)? _onText;
  String _text = '';

  void say(String text) {
    _text = [_text, text].where((s) => s.isNotEmpty).join(' ');
    _onText?.call(_text);
  }

  @override
  Future<TranscriberProblem?> prepare() async => null;

  @override
  Future<void> start({
    required void Function(String text) onText,
    void Function(double level)? onLevel,
    void Function(TranscriberProblem problem)? onProblem,
  }) async {
    _onText = onText;
  }

  @override
  Future<String> stop() async => _text;

  @override
  Future<void> cancel() async {}
}

String _dated(DateTime d, String time) =>
    '${kWeekdayNamesShort[d.weekday - 1]}, ${monthShort(d.month)} ${d.day}, $time';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime.now();
  final noon = DateTime(today.year, today.month, today.day, 12);
  late _Voice voice;

  Future<void> frames(WidgetTester tester, [int ms = 1200]) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> launch(WidgetTester tester, {required String tab}) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'updates_seen_build_v1': 9999,
      'dock_swipe_hint_first_v1': today.millisecondsSinceEpoch ~/ 86400000,
      'shell_state_v1': '{"filter":"$tab","tab":"$tab"}',
    });
    await NoteStorage().save([
      Note(
        id: 'errands',
        title: 'Errands',
        content:
            '- [ ] Pick up the parcel — ${_dated(noon, '5:30 PM')}\n'
            '- [ ] Buy eggs\n',
        tags: const ['todo'],
        type: 'todo',
        updatedAt: noon.subtract(const Duration(hours: 1)),
      ),
      Note(
        id: 'money',
        title: 'Spending',
        content: '',
        tags: const ['finance'],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          MoneyEntry(
            id: 'm1',
            amount: 25000,
            category: 'Food',
            note: 'Lunch',
            date: DateTime(2026, 1, 1, 12),
            type: 'expense',
            currency: 'PHP',
          ),
          MoneyEntry(
            id: 'm2',
            amount: 18000,
            category: 'Transport',
            note: 'Grab home',
            date: DateTime(2026, 1, 1, 18),
            type: 'expense',
            currency: 'PHP',
          ),
        ],
        updatedAt: noon.subtract(const Duration(hours: 2)),
      ),
    ]);
    await ThemeController.create();
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await frames(tester, 2500);
  }

  setUp(() {
    HomeScreen.clock = () => noon;
    voice = _Voice();
    VoiceMemo.isSupported = () => true;
    VoiceMemo.createTranscriber = () => voice;
  });
  tearDown(() {
    HomeScreen.clock = DateTime.now;
    VoiceMemo.reset();
  });

  testWidgets('Home: the locked day, Up next, and finishing a task',
      (tester) async {
    await launch(tester, tab: 'home');

    expect(find.text(monthName(noon.month)), findsOneWidget);
    expect(find.text('UP NEXT'), findsOneWidget);
    expect(find.text('Pick up the parcel'), findsWidgets);

    // Done on the Up next card: the task is finished and leaves the plan.
    await tester.tap(find.text('Done'));
    await frames(tester, 2500);
    expect(find.textContaining('1 done'), findsOneWidget);
  });

  testWidgets('The + menu: pills spring out, + turns into ×, × closes',
      (tester) async {
    await launch(tester, tab: 'home');
    await tester.tap(find.byTooltip('Create'));
    await frames(tester, 700);
    for (final label in ['Speak', 'Task', 'Expense', 'Note']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Close'), findsWidgets);
    await tester.tap(find.byTooltip('Create'), warnIfMissed: false);
    await frames(tester, 700);
    expect(find.text('Expense'), findsNothing);
  });

  testWidgets('+ → Task captures a task that shows up in Tasks',
      (tester) async {
    await launch(tester, tab: 'tasks');
    await tester.tap(find.byTooltip('Create'));
    await frames(tester, 700);
    await tester.tap(find.text('Task'));
    await frames(tester, 700);
    await tester.enterText(
      find.widgetWithText(TextField, 'What’s on your mind?'),
      'Water the plants',
    );
    await frames(tester, 300);
    // The Tasks page behind the sheet has an "Add task" of its own.
    await tester.tap(find.byTooltip('Add task').last);
    await frames(tester, 1500);
    expect(find.text('Water the plants'), findsWidgets);
  });

  testWidgets('Tasks: swipe right finishes a task, with the done line',
      (tester) async {
    await launch(tester, tab: 'tasks');
    await tester.drag(find.text('Buy eggs').first, const Offset(300, 0));
    await frames(tester, 1500);
    expect(find.textContaining('Done: Buy eggs'), findsOneWidget);
    expect(find.textContaining('done ·'), findsWidgets);
  });

  testWidgets('Ledger: day headers, swipe left deletes, Undo brings it back',
      (tester) async {
    await launch(tester, tab: 'notes');
    // Whole pesos on the card.
    expect(find.textContaining('Net −₱430', findRichText: true), findsWidgets);
    await tester.tap(find.text('Spending').first);
    await frames(tester, 2000);

    expect(find.text('THU · JAN 1'), findsOneWidget);
    expect(find.byTooltip('Delete entry'), findsNothing);
    await tester.drag(find.text('Lunch'), const Offset(-300, 0));
    await frames(tester, 1500);
    expect(find.text('Lunch'), findsNothing);
    await tester.tap(find.text('Undo'));
    await frames(tester, 800);
    expect(find.text('Lunch'), findsOneWidget);
  });

  testWidgets('Finance: + logs an expense with the log snackbar',
      (tester) async {
    await launch(tester, tab: 'finance');
    await tester.tap(find.byTooltip('Create'));
    await frames(tester, 700);
    await tester.tap(find.text('Add expense'));
    await frames(tester, 900);
    await tester.enterText(
      find.byWidgetPredicate(
        (w) =>
            w is TextField && (w.decoration?.hintText ?? '').endsWith('0.00'),
      ),
      '120',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Or type your own'),
      'Snacks',
    );
    await frames(tester, 300);
    await tester.tap(find.text('Add Entry'));
    await frames(tester, 1200);
    expect(find.textContaining('logged'), findsWidgets);
  });

  testWidgets('Voice: hold +, words light up, cards drop, the list lands',
      (tester) async {
    await launch(tester, tab: 'home');

    final hold = await tester.startGesture(
      tester.getCenter(find.byTooltip('Create')),
    );
    await tester.pump();
    await frames(tester, 700);
    await hold.up();
    await frames(tester, 1200);
    expect(find.text('On this phone'), findsOneWidget);

    voice.say('I need to buy bread tomorrow and call the plumber');
    await frames(tester, 300);
    final lit = <String>[];
    tester
        .widget<Text>(
          find.byWidgetPredicate(
            (w) =>
                w is Text &&
                (w.textSpan?.toPlainText().contains('plumber') ?? false),
          ),
        )
        .textSpan!
        .visitChildren((s) {
      if (s is TextSpan && s.style?.fontWeight == FontWeight.w600) {
        lit.add(s.text ?? '');
      }
      return true;
    });
    expect(lit, containsAll(['I need to', 'tomorrow']));

    // The sheet's round ✓ (Home's Up next card has a Done too).
    await tester.tap(find.byTooltip('Done'));
    await frames(tester, 1500);
    expect(find.text('To-do list'), findsOneWidget);
    // The ✓ is lit: there are tasks to add.
    expect(
      find.ancestor(
        of: find.byIcon(Icons.check_rounded),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
      findsWidgets,
    );

    await tester.tap(find.byTooltip('Save'));
    await frames(tester, 100);
    expect(find.text('To-do list'), findsOneWidget); // cards dropping
    await frames(tester, 1500);
    expect(find.text('To-do list'), findsNothing);
    expect(find.text('List saved'), findsOneWidget);
  });

  testWidgets('Notes: the swipe-up tip shows beside the full dock',
      (tester) async {
    await launch(tester, tab: 'notes');
    expect(find.text('Swipe up for more'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss tip'));
    await frames(tester, 600);
    expect(find.text('Swipe up for more'), findsNothing);
  });
}
