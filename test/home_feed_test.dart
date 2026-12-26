import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/utils/date_format.dart';
import 'package:typed/widgets/home_day.dart';
import 'package:typed/widgets/home_modules.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';
import 'package:typed/widgets/mobile_nav.dart';
import 'package:typed/widgets/sidebar.dart';
import 'package:typed/widgets/editor.dart';
import 'package:typed/voice/when_parser.dart';

/// A day as a task line writes it ("Sat, Nov 7"), [addDays] from today.
String todayLabel([int addDays = 0]) {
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
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('com.z4yed.typed/widget'),
    (call) async => null,
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('flutter_timezone'),
    (call) async => null,
  );

  ThemeData testTheme() => ThemeData(
        useMaterial3: true,
        extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
      );

  Future<List<Note>> fixtureNotes({bool withPin = true}) async {
    final now = DateTime.now();
    return [
      Note(
        id: 'fin1',
        title: 'Travel budget',
        content: '# Travel',
        tags: ['finance'],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          MoneyEntry(
            id: 'e1',
            amount: 18000, // minor units -> 180.00 PHP
            category: 'transport',
            date: now,
            type: 'expense',
            currency: 'PHP',
          ),
        ],
        updatedAt: now.subtract(const Duration(hours: 12)),
      ),
      Note(
        id: 'todo1',
        title: 'Todo list',
        content: '- [ ] buy milk\n- [x] write spec\n',
        tags: ['todo'],
        type: 'todo',
        updatedAt: now.subtract(const Duration(hours: 12)),
      ),
      Note(
        id: 'txt1',
        title: 'Welcome to Typed',
        content: 'hello world',
        tags: [],
        isPinned: withPin,
        updatedAt: now.subtract(const Duration(minutes: 2)),
      ),
    ];
  }

  Future<void> seedHome({bool withPin = true}) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save(await fixtureNotes(withPin: withPin));
  }

  Future<void> pumpHome(WidgetTester tester, {Size? surface}) async {
    if (surface != null) {
      // setSurfaceSize only resizes the layout root; MediaQuery keeps the
      // default 800x600, so width-gated production code (_selectNote's
      // desktop filter switch, the >=1200 context panel) would never fire.
      // tester.view drives both layout and MediaQuery, like a real window.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(MaterialApp(theme: testTheme(), home: const HomeScreen()));
    // NEVER pumpAndSettle here: the loading-skeleton shimmer controller
    // repeats forever, so pumpAndSettle would time out. Fixed pumps flush
    // the async load and finish the one-shot section stagger.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  /// + → Task: the capture box in a sheet.
  Future<void> openQuickAdd(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Create'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Task'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('mobile home: the locked order, nothing extra',
      (tester) async {
    await seedHome();
    await pumpHome(tester, surface: const Size(390, 844));

    expect(find.text(monthName(HomeScreen.clock().month)), findsOneWidget);
    // Capture lives behind +, not on the page.
    expect(find.text('What’s on your mind?'), findsNothing);
    // Nothing dated: undated tasks wait under Anytime.
    expect(find.text('ANYTIME'), findsOneWidget);
    expect(find.text('buy milk'), findsOneWidget);
    // Recent pages: notes and lists, never the money ledger.
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('Welcome to Typed'), findsOneWidget);
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(find.text('Travel budget'), findsNothing);
    // The swipe tip stays off Home.
    expect(find.text('Swipe up for more'), findsNothing);
    // The money line: spent since payday (no budget set).
    expect(find.textContaining(RegExp(r'₱180 spent$')), findsOneWidget);
    expect(find.text('Set budget'), findsOneWidget);
    // Today's spending hangs under the now line.
    expect(find.textContaining('₱180 spent · '), findsOneWidget);
    for (final gone in [
      'PINNED',
      'JUMP BACK IN',
      'WRITING',
      'QUICK ACTIONS',
      'NEXT UP',
      'THIS MONTH',
      'UNTIL PAYDAY',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.byType(MobileNav), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop home is the same single focused column',
      (tester) async {
    await seedHome();
    await pumpHome(tester, surface: const Size(1440, 900));

    expect(find.byType(Sidebar), findsOneWidget);
    expect(find.byType(MobileNav), findsNothing);
    expect(find.text('ANYTIME'), findsOneWidget);
    expect(find.textContaining(RegExp(r'₱180 spent$')), findsOneWidget);
    // "New page" lives in the sidebar; Home adds no second create control.
    expect(
      find.descendant(
        of: find.byType(Sidebar),
        matching: find.text('New page'),
      ),
      findsOneWidget,
    );
    expect(find.text('New page'), findsOneWidget);
    // One column: the day's title and Recent share a left edge.
    final titleX = tester.getTopLeft(find.byType(HomeDayTitle)).dx;
    final recentX = tester.getTopLeft(find.byType(HomeRecent)).dx;
    expect((titleX - recentX).abs(), lessThan(1));
  });

  testWidgets('today: a tick stays a beat, a left swipe moves it to tomorrow',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    final today = todayLabel();
    await NoteStorage().save([
      Note(
        id: 'todo1',
        title: 'Errands',
        content: '- [ ] first thing — $today\n'
            '- [ ] second thing — $today\n'
            '- [ ] third thing — $today\n',
        tags: ['todo'],
        type: 'todo',
      ),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));

    expect(find.text('first thing'), findsOneWidget);
    expect(find.text('second thing'), findsOneWidget);
    expect(find.textContaining(' — '), findsNothing);

    await tester.drag(find.text('first thing'), const Offset(-300, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('first thing'), findsNothing);
    expect(find.textContaining('Moved to tomorrow'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Complete second thing'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('third thing'), findsOneWidget);
    expect(find.text('1 done · second thing'), findsOneWidget);
    // Snackbars queue (a pending Undo is never dropped): "Done" follows
    // once "Moved to tomorrow" has had its turn.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Done: second thing'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    final saved = await tester.runAsync(() => NoteStorage().loadResult());
    final todo = saved!.items.singleWhere((n) => n.id == 'todo1');
    expect(todo.content, contains('- [x] second thing — $today'));
    expect(todo.content, contains('- [ ] first thing — ${todayLabel(1)}'));
  });

  testWidgets('today: Undo puts a moved task back', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(
        id: 'todo1',
        title: 'Errands',
        content: '- [ ] Pay Meralco — ${todayLabel(-1)}\n'
            '- [ ] Call — ${todayLabel()}\n',
        tags: ['todo'],
        type: 'todo',
      ),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));
    // Overdue says so in its meta line, in the warning colour.
    expect(find.text('Pay Meralco'), findsOneWidget);
    expect(find.text('Due yesterday · Errands'), findsOneWidget);

    await tester.drag(find.text('Pay Meralco'), const Offset(-300, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    // Let the snackbar finish arriving above the dock.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Due yesterday · Errands'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    final saved = await tester.runAsync(() => NoteStorage().loadResult());
    final todo = saved!.items.singleWhere((n) => n.id == 'todo1');
    expect(todo.content, contains('- [ ] Pay Meralco — ${todayLabel(-1)}'));
  });

  testWidgets('today: on a quiet day, undated tasks wait under Anytime',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(
        id: 'todo1',
        title: 'Errands',
        content: '- [ ] Buy eggs\n',
        tags: ['todo'],
        type: 'todo',
      ),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));
    expect(find.text('ANYTIME'), findsOneWidget);
    expect(find.text('Buy eggs'), findsOneWidget);
    // Its list's name is its meta line (Recent lists the list too).
    expect(find.text('Errands'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Complete Buy eggs'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final saved = await tester.runAsync(() => NoteStorage().loadResult());
    final todo = saved!.items.singleWhere((n) => n.id == 'todo1');
    expect(todo.content, '- [x] Buy eggs\n');
  });

  testWidgets('money typed in the capture box logs itself on save',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(id: 'n', title: 'Plain', content: 'words', tags: const []),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));

    await openQuickAdd(tester);
    await tester.enterText(find.byType(TextField).first, 'grab 180');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Transport · Today'), findsOneWidget);
    expect(find.text('₱180'), findsOneWidget);

    await tester.tap(find.byTooltip('Log money'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Transport · Today'), findsNothing);
    final saved = (await NoteStorage().loadResult()).items;
    final entries = saved.expand((n) => n.amounts).toList();
    expect(entries.length, 1);
    expect(entries.single.amount, 18000);
    expect(entries.single.category, 'Transport');
    // Plain words are never money.
    await tester.pump(const Duration(milliseconds: 500));
    await openQuickAdd(tester);
    await tester.enterText(find.byType(TextField).first, 'call mom');
    await tester.pump();
    expect(find.text('Money'), findsNothing);
    expect(find.byTooltip('Add task'), findsOneWidget);
  });

  testWidgets('one typed line can be a task and money, with one Undo',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(id: 'n', title: 'Plain', content: 'words', tags: const []),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));

    await openQuickAdd(tester);
    await tester.enterText(
      find.byType(TextField).first,
      'lunch 250 and call the bank',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Got it: 1 task, 1 expense'), findsOneWidget);
    expect(find.text('Both'), findsOneWidget);
    expect(find.text('Call the bank'), findsOneWidget);
    expect(find.text('₱250'), findsOneWidget);
    // The sheet hugs its cards instead of filling the screen.
    expect(tester.getSize(find.byType(TypeSheet)).height, lessThan(520));
    // Enter accepts the guess.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 600));
    var saved = (await NoteStorage().loadResult()).items;
    expect(saved.expand((n) => n.amounts).single.amount, 25000);
    expect(
      saved.singleWhere((n) => n.title == 'Inbox').content,
      '- [ ] Call the bank\n',
    );

    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 600));
    saved = (await NoteStorage().loadResult()).items;
    expect(saved.expand((n) => n.amounts), isEmpty);
    expect(saved.where((n) => n.title == 'Inbox'), isEmpty);
  });

  testWidgets('the typing sheet fits a small phone with the keyboard up',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(id: 'n', title: 'Plain', content: 'words', tags: const []),
    ]);
    await pumpHome(tester, surface: const Size(360, 640));
    await openQuickAdd(tester);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 290 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(
      find.byType(TextField).first,
      'lunch 250, coffee 120 and call the bank tomorrow and text mama friday',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    // The save key stays above the keyboard.
    final save = find.byIcon(Icons.check_rounded).last;
    expect(tester.getBottomLeft(save).dy, lessThan(640 - 290));
  });

  testWidgets('one tap overrides what the capture box guessed',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(id: 'n', title: 'Plain', content: 'words', tags: const []),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));

    await openQuickAdd(tester);
    final field = find.byType(TextField).first;
    await tester.enterText(field, 'passport photos');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Save note'), findsOneWidget);
    await tester.tap(find.text('Task').last);
    await tester.pump();
    // The keyboard stays up through the tap.
    expect(tester.testTextInput.isVisible, isTrue);
    // The choice holds while the line grows.
    await tester.enterText(field, 'passport photos and frame');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Add task'));
    await tester.pump(const Duration(milliseconds: 600));
    final saved = (await NoteStorage().loadResult()).items;
    expect(
      saved.singleWhere((n) => n.title == 'Inbox').content,
      '- [ ] Passport photos and frame\n',
    );
  });

  testWidgets('today says so when nothing is waiting', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(id: 'n', title: 'Plain', content: 'words', tags: const []),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));
    // Nothing anywhere: one quiet line pointing at +.
    expect(find.text('Nothing planned. Tap + to add a task.'), findsOneWidget);
    expect(find.text('UP NEXT'), findsNothing);
  });

  testWidgets('capture saves a note, or files a task into Inbox',
      (tester) async {
    await seedHome();
    await pumpHome(tester, surface: const Size(390, 844));

    await openQuickAdd(tester);
    final field = find.widgetWithText(TextField, 'What’s on your mind?');
    await tester.enterText(field, 'Call the landlord');
    // The save key fades in once there is text.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Add task'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600)); // the sheet leaves
    await tester.pump();
    expect(find.text('Call the landlord'), findsOneWidget);
    expect(find.textContaining('Added to Inbox'), findsOneWidget);

    await openQuickAdd(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'What’s on your mind?'),
      'Gift idea: a good fountain pen',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Save note'));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.pump(const Duration(seconds: 2));
    final saved = await tester.runAsync(() => NoteStorage().loadResult());
    final notes = saved!.items;
    final inbox = notes.singleWhere((n) => n.title == 'Inbox');
    expect(inbox.type, 'todo');
    expect(inbox.content, '- [ ] Call the landlord\n');
    expect(
      notes.where((n) => n.title == 'Gift idea: a good fountain pen'),
      hasLength(1),
    );
  });

  testWidgets('tapping a recent page opens the editor', (tester) async {
    await seedHome();
    await pumpHome(tester, surface: const Size(390, 844));
    await tester.pump();

    final card = find.text('Welcome to Typed');
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('RECENT'), findsNothing);
    expect(find.byType(MobileNav), findsNothing);
  });

  testWidgets('desktop recent tap opens the note in the three-pane editor',
      (tester) async {
    await seedHome();
    // 1100px: desktop shell (>=1024) but below the 1200px context-panel
    // threshold, keeping the assertion surface to list + editor.
    await pumpHome(tester, surface: const Size(1100, 900));

    final card = find.text('Welcome to Typed').last;
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    // One more frame: the AnimatedSwitcher prunes the outgoing home child
    // in a status-listener setState that lands on the next pump.
    await tester.pump();

    expect(find.text('RECENT'), findsNothing);
    expect(find.byType(Editor), findsOneWidget);
  });

  testWidgets('money stays in the dominant currency', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    final now = DateTime.now();
    await NoteStorage().save([
      Note(
        id: 'fin2',
        title: 'Daily spend',
        content: '# Mixed',
        tags: ['finance'],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          MoneyEntry(
            id: 'm1',
            amount: 18000,
            category: 'Food',
            date: now,
            type: 'expense',
            currency: 'PHP',
          ),
          MoneyEntry(
            id: 'm2',
            amount: 999,
            category: 'Food',
            date: now,
            type: 'expense',
            currency: 'USD',
          ),
        ],
        updatedAt: now,
      ),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));

    // ₱180 in the dominant currency; USD is never summed in (the old
    // code produced '₱189.99').
    expect(find.textContaining(RegExp(r'₱180 spent$')), findsOneWidget);
    expect(find.textContaining('190'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with a budget, Home says what is left until payday',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
      'cutoff_budget_v1': '{"amount":1000000,"currency":"PHP"}',
    });
    await NoteStorage().save(await fixtureNotes());
    await pumpHome(tester, surface: const Size(390, 844));
    // The daily amount leads; the total is the small line.
    expect(find.text(' a day'), findsOneWidget);
    expect(find.textContaining('₱9,820 left'), findsOneWidget);
    // On pace is the quiet default: no badge.
    expect(find.text('On pace'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no money and no budget: the payday card asks for a first entry',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(id: 'n', title: 'Plain', content: 'words', tags: const []),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));
    expect(find.text('Log an expense'), findsOneWidget);
    expect(find.textContaining('spent since'), findsNothing);
  });

  testWidgets('on payday, the last cutoff is summed up until Later',
      (tester) async {
    final n = DateTime.now();
    HomeScreen.clock = () => DateTime(n.year, n.month, 15, 12);
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
      'cutoff_budget_v1': '{"amount":1000000,"currency":"PHP"}',
    });
    await NoteStorage().save([
      Note(
        id: 'fin',
        title: 'Spending',
        content: '',
        tags: const [],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          MoneyEntry(
            id: 'a',
            amount: 882000,
            category: 'Food',
            date: DateTime(n.year, n.month, 5, 12),
            type: 'expense',
          ),
        ],
      ),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));
    expect(find.text('PAYDAY'), findsOneWidget);
    expect(find.textContaining('₱1,180 kept'), findsOneWidget);
    expect(find.text('₱8,820 of ₱10,000 · most on Food'), findsOneWidget);
    // The summary stands in for the countdown on payday.
    expect(find.text('UNTIL PAYDAY'), findsNothing);

    await tester.ensureVisible(find.text('Later'));
    await tester.tap(find.text('Later'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('PAYDAY'), findsNothing);
    expect(find.textContaining('₱10,000 left'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('payday_card_seen_v1'), isNotNull);
  });

  testWidgets('home fits a 320px phone without overflow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([
      Note(
        id: 'todo1',
        title: 'A list with a rather long name that will not fit',
        content: '- [ ] A long task that goes on well past one line of text'
            ' — ${todayLabel()}\n'
            '- [ ] another — ${todayLabel()}\n',
        tags: ['todo'],
        type: 'todo',
      ),
    ]);
    await pumpHome(tester, surface: const Size(320, 640));
    expect(find.textContaining('A long task'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zero notes: Home shows empty sections and opens the picker',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    await NoteStorage().save([]);
    await pumpHome(tester, surface: const Size(390, 844));

    // Each Home section says what it will hold, with one way to fill it.
    expect(find.text('No notes yet'), findsOneWidget);
    expect(find.text('Log an expense'), findsOneWidget);
    expect(find.text('Nothing planned. Tap + to add a task.'), findsOneWidget);

    // At full scroll the last action clears the floating dock.
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -2000),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Write a note'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Blank note'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one note: the notes empty state gives way to Recent', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
    });
    final now = DateTime.now();
    await NoteStorage().save([
      Note(
        id: 'txt1',
        title: 'Welcome to Typed',
        content: 'hello world',
        tags: [],
        updatedAt: now,
      ),
    ]);
    await pumpHome(tester, surface: const Size(390, 844));

    expect(find.text('No notes yet'), findsNothing);
  });
}