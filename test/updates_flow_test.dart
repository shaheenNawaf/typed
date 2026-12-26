import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/theme/theme_controller.dart';
import 'package:typed/utils/app_version.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/utils/release_notes.dart';
import 'package:typed/voice/transcriber.dart';
import 'package:typed/widgets/home_day.dart' show HomeMoneyLine;
import 'package:typed/widgets/home_modules.dart' show HomeWeekStrip;
import 'package:typed/widgets/settings_sheet.dart';
import 'package:typed/widgets/whats_new.dart';
import 'package:typed/widgets/workspace_sheet.dart';

const _newTitle = 'A task and a spend in one line';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Midday: time-of-day features (evening prompt, greeting) stay fixed.
  DateTime noon() {
    final today = DateTime.now();
    return DateTime(today.year, today.month, today.day, 12);
  }

  setUp(() {
    HomeScreen.clock = noon;
    HomeScreen.appBuild = () => 14;
  });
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

  /// An install with a note of its own. [seen] is the last build looked at.
  Future<void> pumpHome(
    WidgetTester tester, {
    int? seen,
    Map<String, Object> prefs = const {},
    Size size = const Size(390, 844),
  }) async {
    // A launch of its own, when a test launches twice.
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'dock_swipe_hint_seen_v1': true,
      'shell_state_v1': '{"filter":"home","tab":"home"}',
      'updates_seen_build_v1': ?seen,
      ...prefs,
    });
    await NoteStorage().save([
      Note(id: 'x', title: 'Existing', content: 'hi', tags: const []),
    ]);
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

  Future<int?> seenBuild() async =>
      (await SharedPreferences.getInstance()).getInt('updates_seen_build_v1');

  Future<String?> firstDay() async =>
      (await SharedPreferences.getInstance()).getString('updates_row_first_v1');

  testWidgets('an update shows a row that opens the notes', (tester) async {
    await pumpHome(tester, seen: 13);
    expect(find.text('Updated to 0.3.5'), findsOneWidget);
    expect(find.text(_newTitle), findsNothing);

    await tap(tester, find.text('See what’s new'));

    expect(find.text(_newTitle), findsOneWidget);
    expect(await seenBuild(), 14);
    expect(find.byType(HomeUpdateRow), findsNothing);
  });

  testWidgets('× puts it away for good', (tester) async {
    await pumpHome(tester, seen: 13);
    expect(await firstDay(), '14:${localEpochDay(noon())}');

    await tap(
      tester,
      find.descendant(
        of: find.byType(HomeUpdateRow),
        matching: find.byTooltip('Dismiss'),
      ),
    );

    expect(find.byType(HomeUpdateRow), findsNothing);
    expect(find.text(_newTitle), findsNothing);
    expect(await seenBuild(), 14);
    expect(await firstDay(), isNull);
  });

  testWidgets('no record: only the newest is new', (tester) async {
    await pumpHome(tester);
    await tap(tester, find.text('See what’s new'));

    expect(find.text(_newTitle), findsOneWidget);
    expect(find.text('A shorter introduction'), findsOneWidget);
    expect(find.text('Up next'), findsNothing);

    await tap(tester, find.text('Earlier updates'));
    expect(find.text('Up next'), findsOneWidget);
  });

  testWidgets('the row retires after seven days', (tester) async {
    final today = localEpochDay(noon());
    await pumpHome(
      tester,
      seen: 13,
      prefs: {'updates_row_first_v1': '14:${today - 7}'},
    );
    expect(find.byType(HomeUpdateRow), findsNothing);
    expect(await seenBuild(), 14);

    await pumpHome(
      tester,
      seen: 13,
      prefs: {'updates_row_first_v1': '14:${today - 6}'},
    );
    expect(find.byType(HomeUpdateRow), findsOneWidget);
    expect(await seenBuild(), 13);
  });

  testWidgets('a newer build restarts the seven days', (tester) async {
    await pumpHome(tester, seen: 13, prefs: {'updates_row_first_v1': '13:0'});

    expect(find.byType(HomeUpdateRow), findsOneWidget);
    expect(await firstDay(), '14:${localEpochDay(noon())}');
  });

  testWidgets('this build never shows the next one', (tester) async {
    HomeScreen.appBuild = () => kAppBuild;
    await pumpHome(tester);
    expect(find.text('Updated to 0.3.4'), findsOneWidget);

    await pumpHome(tester, seen: 13);
    expect(find.byType(HomeUpdateRow), findsNothing);
  });

  testWidgets('going back a build shows nothing', (tester) async {
    HomeScreen.appBuild = () => 13;
    await pumpHome(tester, seen: 14);

    expect(find.byType(HomeUpdateRow), findsNothing);
    expect(await seenBuild(), 14);
  });

  testWidgets('the row sits between the week and the money', (tester) async {
    HomeScreen.clock = () => DateTime(2026, 11, 10, 12);
    await pumpHome(
      tester,
      seen: 13,
      prefs: {'cutoff_budget_v1': '{"amount":1000000,"currency":"PHP"}'},
    );

    final week = tester.getRect(find.byType(HomeWeekStrip));
    final row = tester.getRect(find.byType(HomeUpdateRow));
    final money = tester.getRect(find.byType(HomeMoneyLine));
    expect(week.top, lessThan(row.top));
    expect(row.top, lessThan(money.top));
    // The money line keeps its place close under what is above it.
    expect(money.top - row.bottom, 16);
  });

  testWidgets('the row shows on a wide screen', (tester) async {
    await pumpHome(tester, seen: 13, size: const Size(1280, 900));

    expect(find.byType(HomeUpdateRow), findsOneWidget);
  });

  testWidgets('the first intro counts as caught up', (tester) async {
    await pumpHome(tester, prefs: {'onboarding_flow_complete_v1': false});

    await tap(tester, find.text('Skip'));

    expect(find.byType(HomeWeekStrip), findsOneWidget);
    expect(find.byType(HomeUpdateRow), findsNothing);
    expect(await seenBuild(), 14);
  });

  testWidgets('Settings has What’s new and the version', (tester) async {
    await ThemeController.create();
    // The dock's tip, not on Home, is a way into Settings.
    await pumpHome(
      tester,
      seen: 14,
      prefs: {
        'dock_swipe_hint_seen_v1': false,
        'shell_state_v1': '{"filter":"notes","tab":"notes"}',
      },
    );
    await tap(tester, find.text('Swipe up for more'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(WorkspaceSheet),
        matching: find.byTooltip('Settings'),
      ),
    );

    Finder inSettings(String text) => find.descendant(
      of: find.byType(SettingsSheet),
      matching: find.text(text),
    );
    expect(inSettings('What’s new'), findsOneWidget);
    expect(inSettings('How Typed works'), findsOneWidget);
    expect(inSettings('Typed $kAppVersion ($kAppBuild)'), findsOneWidget);

    await tap(tester, inSettings('What’s new'));

    expect(find.byType(SettingsSheet), findsNothing);
    expect(find.text(_newTitle), findsOneWidget);
  });

  for (final phone in [false, true]) {
    testWidgets('the notes a ${phone ? 'phone' : 'computer'} is shown', (
      tester,
    ) async {
      VoiceMemo.isSupported = () => phone;
      await pumpHome(tester, seen: 9);
      await tap(tester, find.text('See what’s new'));

      final onlyPhones = phone ? findsOneWidget : findsNothing;
      expect(find.text('One + for everything'), onlyPhones);
      expect(find.text('A better voice model'), onlyPhones);
      expect(find.text('Voice language'), onlyPhones);
      await tap(tester, find.text('Earlier updates'));
      expect(find.text('A Today widget'), onlyPhones);
      expect(find.text('Money until payday'), findsOneWidget);
    });
  }

  testWidgets('a first day from a clock that was ahead starts again', (
    tester,
  ) async {
    final today = localEpochDay(noon());
    await pumpHome(
      tester,
      seen: 13,
      prefs: {'updates_row_first_v1': '14:${today + 400}'},
    );
    expect(find.byType(HomeUpdateRow), findsOneWidget);
    final kept = await firstDay();
    expect(kept, '14:$today');

    final now = noon();
    HomeScreen.clock = () => DateTime(now.year, now.month, now.day + 7, 12);
    await pumpHome(tester, seen: 13, prefs: {'updates_row_first_v1': kept!});
    expect(find.byType(HomeUpdateRow), findsNothing);
  });

  for (final end in ['Skip', 'Get started']) {
    testWidgets('a replay ended with $end leaves the update row', (
      tester,
    ) async {
      await ThemeController.create();
      final day = '14:${localEpochDay(noon()) - 2}';
      // The dock's tip, not on Home, is a way into Settings.
      await pumpHome(
        tester,
        seen: 13,
        prefs: {
          'updates_row_first_v1': day,
          'dock_swipe_hint_seen_v1': false,
          'shell_state_v1': '{"filter":"notes","tab":"notes"}',
        },
      );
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
        find.descendant(
          of: find.byType(SettingsSheet),
          matching: find.text('Replay introduction'),
        ),
      );
      if (end == 'Get started') {
        await tap(tester, find.text('Next'));
        await tap(tester, find.text('Next'));
      }
      await tap(tester, find.text(end));

      expect(await seenBuild(), 13);
      expect(await firstDay(), day);
      await tap(tester, find.byTooltip('Home'));
      expect(find.byType(HomeUpdateRow), findsOneWidget);
    });
  }

  testWidgets('an older build never lowers the last one seen', (tester) async {
    await ThemeController.create();
    HomeScreen.appBuild = () => 13;
    await pumpHome(
      tester,
      seen: 14,
      prefs: {
        'dock_swipe_hint_seen_v1': false,
        'shell_state_v1': '{"filter":"notes","tab":"notes"}',
      },
    );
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
      find.descendant(
        of: find.byType(SettingsSheet),
        matching: find.text('What’s new'),
      ),
    );

    expect(find.text('Typed 0.3.4'), findsOneWidget);
    expect(await seenBuild(), 14);
  });

  testWidgets('several releases skipped are all shown', (tester) async {
    VoiceMemo.isSupported = () => true;
    await pumpHome(tester, seen: 11);
    await tap(tester, find.text('See what’s new'));

    for (final v in ['0.3.5', '0.3.4', '0.3.3']) {
      expect(find.text('Typed $v'), findsOneWidget);
    }
    expect(find.text('Typed 0.3.2'), findsNothing);

    await tap(tester, find.text('Earlier updates'));
    for (final r in releasesUpTo(14)) {
      expect(find.text('Typed ${r.version}'), findsOneWidget);
    }
  });
}
