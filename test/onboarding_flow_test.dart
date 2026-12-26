import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/theme/theme_controller.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/utils/onboarding.dart';
import 'package:typed/voice/transcriber.dart';
import 'package:typed/widgets/brand_mark.dart';
import 'package:typed/widgets/settings_sheet.dart';
import 'package:typed/widgets/the_dot.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';
import 'package:typed/widgets/workspace_header.dart';
import 'package:typed/widgets/workspace_sheet.dart';

/// A phone that cannot listen.
class _CannotListen implements Transcriber {
  @override
  Future<TranscriberProblem?> prepare() async => TranscriberProblem.unavailable;

  @override
  Future<void> start({
    required void Function(String text) onText,
    required void Function(TranscriberProblem problem) onProblem,
    void Function(double level)? onLevel,
  }) async {}

  @override
  Future<String> stop() async => '';

  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Midday: time-of-day features (evening prompt, greeting) stay fixed.
  DateTime noon() {
    final today = DateTime.now();
    return DateTime(today.year, today.month, today.day, 12);
  }

  setUp(() => HomeScreen.clock = noon);
  tearDown(() {
    HomeScreen.clock = DateTime.now;
    HomeScreen.appBuild = () => 0;
    VoiceMemo.reset();
  });
  for (final ch in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: const HomeScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> pumpHome(
    WidgetTester tester,
    List<Note> notes, {
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'dock_swipe_hint_seen_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
      ...prefs,
    });
    await NoteStorage().save(notes);
    await pumpApp(tester);
  }

  /// Home on the Notes tab, where the dock's tip is a way into Settings.
  Future<void> pumpForSettings(
    WidgetTester tester,
    List<Note> notes, {
    Map<String, Object> prefs = const {},
    Size size = const Size(390, 844),
  }) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"notes","tab":"notes"}',
      ...prefs,
    });
    await ThemeController.create();
    await NoteStorage().save(notes);
    await pumpApp(tester, size: size);
  }

  // For the tests that open a note. The test font draws every letter as a
  // full square, so the editor's toolbar needs more room than on a phone.
  const roomy = Size(600, 844);

  Future<void> fromSettings(WidgetTester tester, String row) async {
    await tap(tester, find.text('Swipe up for more'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(WorkspaceSheet),
        matching: find.byTooltip('Settings'),
      ),
    );
    await tap(
      tester,
      find.descendant(of: find.byType(SettingsSheet), matching: find.text(row)),
    );
  }

  Future<List<Note>> stored() async => (await NoteStorage().loadResult()).items;

  Note plain() =>
      Note(id: 'x', title: 'Existing', content: 'hi', tags: const []);

  Note starter(String Function(String examples) content) {
    final n = createStarterTasks(noon(), voice: false);
    n.content = content(n.content);
    return n;
  }

  testWidgets('a first launch: the intro, then Home with examples', (
    tester,
  ) async {
    HomeScreen.appBuild = () => 14;
    VoiceMemo.isSupported = () => true;
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tap(tester, find.text('Skip'));

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Swipe me right to finish'), findsOneWidget);
    expect(find.text('Hold + and say what’s on your mind'), findsOneWidget);
    expect(find.text('See what’s new'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_flow_complete_v1'), isTrue);
    expect(prefs.containsKey('payday_v1'), isFalse);
    expect(prefs.containsKey('cutoff_budget_v1'), isFalse);
    expect(prefs.getInt('updates_seen_build_v1'), 14);
  });

  // The mark in Home's header, and whether its full stop is drawn.
  Finder mark() => find.descendant(
    of: find.byType(WorkspaceHeader),
    matching: find.byType(BrandMark),
  );
  bool stop(WidgetTester tester) =>
      tester.widget<BrandMark>(mark()).accent == null;

  testWidgets('leaving: the dot lands as the full stop of Home', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(stop(tester), isFalse);

    // Home is in use at once, through what is left of the introduction.
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Search').hitTestable(), findsOneWidget);

    Offset? at;
    double? r;
    var frames = 0;
    while (find.byType(OnboardingScreen).evaluate().isNotEmpty) {
      expect(stop(tester), isFalse);
      for (final d in tester.stateList<DotActorState>(find.byType(DotActor))) {
        if (!d.widget.eyes || !d.has) continue;
        at = (d.context.findRenderObject()! as RenderBox).localToGlobal(
          d.spot.at,
        );
        r = d.spot.r;
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(++frames, lessThan(60));
    }
    final to =
        tester.getTopLeft(mark()) +
        BrandMark.stopAt * tester.getSize(mark()).width;
    expect((at! - to).distance, lessThan(1));
    expect(r, closeTo(BrandMark.stopRadius * 20, 0.2));
    expect(stop(tester), isTrue);
    expect(tester.takeException(), isNull);
    await settle(tester);
  });

  testWidgets('back while it is leaving is for Home, not the intro', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    await tap(tester, find.text('Next'));
    await tester.tap(find.text('Skip'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('into a note and straight back: two headers for a moment', (
    tester,
  ) async {
    await pumpForSettings(tester, [plain()], size: roomy);
    await tester.tap(find.text('Existing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(mark(), findsNWidgets(2));
    await settle(tester);
    expect(mark(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with reduced motion Home is simply there', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(stop(tester), isTrue);
    await settle(tester);
  });

  testWidgets('on a wide screen, without the mark, it only fades', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, size: const Size(1280, 800));
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await settle(tester);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('payday and budget from the intro are kept', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);

    await tap(tester, find.text('Next'));
    await tap(tester, find.text('10th & 25th'));
    await tap(tester, find.text('Next'));
    await tester.enterText(
      find.descendant(
        of: find.byType(OnboardingScreen),
        matching: find.byType(TextField),
      ),
      '5000',
    );
    await tap(tester, find.text('Get started'));

    expect(find.byType(OnboardingScreen), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('payday_v1'), '{"days":[10,25]}');
    expect(
      prefs.getString('cutoff_budget_v1'),
      '{"amount":500000,"currency":"PHP"}',
    );
  });

  // Spaced unlike jsonEncode writes them, so any rewrite would show.
  const payday = '{"days": [10, 25]}';
  const budget = '{"amount": 1234567, "currency": "PHP"}';
  const settings = <String, Object>{
    'payday_v1': payday,
    'cutoff_budget_v1': budget,
    'shell_state_v1':
        '{"filter":"notes","tab":"notes","financeMode":"advanced"}',
  };

  testWidgets('replaying and skipping changes nothing', (tester) async {
    await pumpForSettings(tester, [plain()], prefs: settings);
    await fromSettings(tester, 'Replay introduction');
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tap(tester, find.text('Skip'));

    expect(find.byType(OnboardingScreen), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('payday_v1'), payday);
    expect(prefs.getString('cutoff_budget_v1'), budget);
    expect(
      prefs.getString('shell_state_v1'),
      contains('"financeMode":"advanced"'),
    );
  });

  testWidgets('emptying the budget on a replay removes it', (tester) async {
    await pumpForSettings(tester, [plain()], prefs: settings);
    await fromSettings(tester, 'Replay introduction');

    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Next'));
    final field = find.descendant(
      of: find.byType(OnboardingScreen),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).controller!.text, '12346');
    await tester.enterText(field, '');
    await tap(tester, find.text('Get started'));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('cutoff_budget_v1'), isFalse);
    expect(prefs.getString('payday_v1'), payday);
  });

  testWidgets('Clear examples keeps my task, and Undo restores everything', (
    tester,
  ) async {
    final note = starter((e) => '$e\n- [ ] Buy rice');
    final original = note.content;
    await pumpHome(tester, [note]);
    expect(find.text('Swipe me right to finish'), findsOneWidget);

    await tap(tester, find.text('Clear examples'));

    expect(find.text('Buy rice'), findsOneWidget);
    expect(find.text('Swipe me right to finish'), findsNothing);
    expect(find.text('Plan the weekend'), findsNothing);
    expect(find.text('Clear examples'), findsNothing);
    expect((await stored()).single.content, '- [ ] Buy rice');

    await tester.tap(find.text('Undo'));
    await settle(tester);

    expect((await stored()).single.content, original);
    expect(find.text('Swipe me right to finish'), findsOneWidget);
    expect(find.text('Clear examples'), findsOneWidget);
  });

  testWidgets('Undo after an edit puts the examples back and keeps the edit', (
    tester,
  ) async {
    final note = starter((e) => '$e\n- [ ] Buy rice');
    final original = note.content;
    await pumpHome(tester, [note]);
    await tap(tester, find.text('Clear examples'));

    await tester.tap(find.bySemanticsLabel('Complete Buy rice'));
    await settle(tester);
    expect((await stored()).single.content, contains('- [x] Buy rice'));

    await tester.tap(find.text('Undo'));
    await settle(tester);

    final lines = (await stored()).single.content.trim().split('\n');
    final examples = original.split('\n')..remove('- [ ] Buy rice');
    expect(lines.sublist(0, examples.length), examples);
    expect(lines.sublist(examples.length), hasLength(1));
    expect(lines.last, startsWith('- [x] Buy rice'));
  });

  testWidgets('finished examples retire at launch, my task stays', (
    tester,
  ) async {
    await pumpHome(tester, [
      starter((e) => '${e.replaceAll('- [ ]', '- [x]')}\n- [ ] Buy rice'),
    ]);

    expect((await stored()).single.content, '- [ ] Buy rice');
    expect(find.text('Clear examples'), findsNothing);
  });

  testWidgets('a list of finished examples only goes away', (tester) async {
    await pumpHome(tester, [
      starter((e) => e.replaceAll('- [ ]', '- [x]')),
      plain(),
    ]);

    expect((await stored()).map((n) => n.id), ['x']);
  });

  /// The example list holding an expense of the user's.
  Note spentOn(String Function(String examples) content) =>
      starter(content)
        ..amounts.add(
          MoneyEntry(
            id: 'mine',
            amount: 5000,
            category: 'Food & Drink',
            date: noon(),
            note: 'Rice',
            type: 'expense',
            currency: 'PHP',
          ),
        );

  testWidgets('money on the example list is kept when it retires', (
    tester,
  ) async {
    await pumpHome(tester, [spentOn((e) => e.replaceAll('- [ ]', '- [x]'))]);

    final note = (await stored()).single;
    expect(note.content.trim(), isEmpty);
    expect(note.amounts.map((e) => e.id), ['mine']);
  });

  testWidgets('money on the example list is kept by Clear examples', (
    tester,
  ) async {
    await pumpHome(tester, [spentOn((e) => e)]);

    await tap(tester, find.text('Clear examples'));

    final note = (await stored()).single;
    expect(note.content.trim(), isEmpty);
    expect(note.amounts.map((e) => e.id), ['mine']);
  });

  testWidgets('a trashed example list offers nothing to clear', (tester) async {
    await pumpHome(tester, [starter((e) => e)..isDeleted = true, plain()]);

    expect(find.text('Existing'), findsOneWidget);
    expect(find.text('Clear examples'), findsNothing);
  });

  testWidgets('How Typed works leaves the old welcome note alone', (
    tester,
  ) async {
    final old = Note(
      id: 'o_welcome',
      title: 'Welcome to Typed',
      content: 'My own scribbles.',
      tags: const [],
      updatedAt: DateTime(2026, 1, 1),
    );
    await pumpForSettings(tester, [old], size: roomy);

    await fromSettings(tester, 'How Typed works');

    expect(find.text('Added to Notes'), findsOneWidget);
    final notes = await stored();
    expect(notes, hasLength(2));
    final guide = notes.firstWhere((n) => n.id != 'o_welcome');
    expect(guide.title, kHowTypedWorksTitle);
    expect(guide.id, endsWith('_welcome'));
    final kept = notes.firstWhere((n) => n.id == 'o_welcome');
    expect(kept.title, 'Welcome to Typed');
    expect(kept.content, 'My own scribbles.');
    expect(kept.updatedAt, DateTime(2026, 1, 1));
  });

  testWidgets('a trashed guide is not opened', (tester) async {
    final trashed = createGuideNote(noon(), voice: false)..isDeleted = true;
    await pumpForSettings(tester, [trashed], size: roomy);

    await fromSettings(tester, 'How Typed works');

    final notes = await stored();
    expect(notes, hasLength(2));
    final live = notes.where((n) => !n.isDeleted).single;
    expect(live.id, isNot(trashed.id));
    expect(live.title, kHowTypedWorksTitle);
  });

  testWidgets('an archived guide is not opened', (tester) async {
    final archived = createGuideNote(noon(), voice: false)..isArchived = true;
    await pumpForSettings(tester, [archived], size: roomy);

    await fromSettings(tester, 'How Typed works');

    expect(find.text('Added to Notes'), findsOneWidget);
    final notes = await stored();
    expect(notes, hasLength(2));
    final live = notes.where((n) => !n.isArchived).single;
    expect(live.id, isNot(archived.id));
    expect(live.title, kHowTypedWorksTitle);
  });

  testWidgets('a live guide is opened, not copied', (tester) async {
    final guide = createGuideNote(noon(), voice: false);
    await pumpForSettings(tester, [plain(), guide], size: roomy);

    await fromSettings(tester, 'How Typed works');

    expect(await stored(), hasLength(2));
    expect(find.text('Added to Notes'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('shell_state_v1'),
      allOf(contains('"noteId":"${guide.id}"'), contains('"showEditor":true')),
    );
  });

  testWidgets('a phone that cannot listen can type instead', (tester) async {
    VoiceMemo.isSupported = () => true;
    VoiceMemo.createTranscriber = _CannotListen.new;
    await pumpHome(tester, [plain()]);

    await tap(tester, find.byTooltip('Create'));
    await tap(tester, find.text('Speak'));
    await tap(tester, find.text('Type instead'));

    expect(find.byType(VoiceMemoSheet), findsNothing);
    expect(find.text('What’s on your mind?'), findsOneWidget);
  });

  for (final wide in [true, false]) {
    testWidgets('a first day ${wide ? 'on a wide screen' : 'on a phone'}: '
        'the + example ${wide ? 'is left out' : 'is there'}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpApp(
        tester,
        size: wide ? const Size(1280, 900) : const Size(390, 844),
      );
      await tap(tester, find.text('Skip'));

      expect(find.text('Swipe me right to finish'), findsOneWidget);
      expect(
        find.text('Tap + and type what’s on your mind'),
        wide ? findsNothing : findsOneWidget,
      );
      expect(find.text('Hold + and say what’s on your mind'), findsNothing);
    });
  }

  testWidgets('a replay sets a new budget in the money’s own currency', (
    tester,
  ) async {
    final ledger = Note(
      id: 'f',
      title: 'Spending',
      content: '',
      tags: const ['finance'],
      type: 'expense',
      currency: 'USD',
      amounts: [
        MoneyEntry(
          id: 'm1',
          amount: 1200,
          category: 'Food & Drink',
          date: noon(),
          note: 'Lunch',
          type: 'expense',
          currency: 'USD',
        ),
      ],
    );
    await pumpForSettings(tester, [ledger]);
    await fromSettings(tester, 'Replay introduction');

    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Next'));
    final onboarding = find.byType(OnboardingScreen);
    expect(
      find.descendant(of: onboarding, matching: find.text(r'$')),
      findsOneWidget,
    );
    await tester.enterText(
      find.descendant(of: onboarding, matching: find.byType(TextField)),
      '200',
    );
    await tap(tester, find.text('Get started'));

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('cutoff_budget_v1'),
      '{"amount":20000,"currency":"USD"}',
    );
  });

  testWidgets('Undo after bolding a line keeps the bold', (tester) async {
    final note = starter((e) => '$e\n- [ ] Buy rice');
    // As the editor saves it.
    note.doc = note.doc;
    final original = note.content;
    await pumpHome(tester, [note]);
    await tap(tester, find.text('Clear examples'));

    // Only the formatting changes, so the plain view reads as it did.
    final live =
        ((tester.state(find.byType(HomeScreen)) as dynamic).notes as List<Note>)
            .single;
    final plainView = live.content;
    live.doc = [
      {
        'insert': 'Buy rice',
        'attributes': {'bold': true},
      },
      {
        'insert': '\n',
        'attributes': {'list': 'unchecked'},
      },
    ];
    expect(live.content, plainView);

    await tester.tap(find.text('Undo'));
    await settle(tester);

    final back = (await stored()).single;
    expect(back.content.trim(), original.trim());
    expect(
      back.doc.any(
        (op) =>
            op['insert'] == 'Buy rice' &&
            (op['attributes'] as Map?)?['bold'] == true,
      ),
      isTrue,
      reason: '${back.doc}',
    );
  });

  testWidgets('a replay keeps the currency of the budget it edits', (
    tester,
  ) async {
    await pumpForSettings(
      tester,
      [plain()],
      prefs: {'cutoff_budget_v1': '{"amount":1234500,"currency":"USD"}'},
    );
    await fromSettings(tester, 'Replay introduction');
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Next'));
    await tester.enterText(
      find.descendant(
        of: find.byType(OnboardingScreen),
        matching: find.byType(TextField),
      ),
      '300',
    );
    await tap(tester, find.text('Get started'));

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('cutoff_budget_v1'),
      '{"amount":30000,"currency":"USD"}',
    );
  });

  testWidgets('a replay opens with the current payday selected', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpForSettings(tester, [plain()], prefs: settings);
    await fromSettings(tester, 'Replay introduction');
    await tap(tester, find.text('Next'));

    expect(
      tester.getSemantics(find.text('10th & 25th')),
      containsSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('15th & 30th')),
      containsSemantics(isSelected: false),
    );
    semantics.dispose();
  });
}
