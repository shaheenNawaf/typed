// Store screenshots: the real app on seeded demo data, captured screen by
// screen in light and dark. Not part of the E2E suite; run it with
//
//   flutter drive --driver=test_driver/store_shots.dart \
//     --target=integration_test/store_shots_test.dart -d web-server \
//     --browser-name=chrome --headless --browser-dimension=412x876@3
//
// PNGs land in build/store_shots/. docs/store-screenshots/ frames them.

import 'dart:js_interop';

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

@JS('eval')
external JSAny? _jsEval(JSString code);

/// Every frame shows one Friday, 11 Dec 2026, at 6:09 PM. Move the
/// browser's clock there (it keeps running from that moment), since
/// DateTime.now() reads Date.now() and the app uses it for "today",
/// periods, paydays and the Notes list's "1h ago".
void _pinDemoDay() {
  final shift = DateTime(2026, 12, 11, 18, 9)
      .difference(DateTime.now())
      .inMilliseconds;
  _jsEval('(function(n){var o=Date.now;Date.now=function(){return o.call(Date)+n;};})'
          '($shift)'
      .toJS);
}

void main() {
  _pinDemoDay();
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime.now();
  DateTime at(int h, int m, [int daysAgo = 0]) =>
      DateTime(today.year, today.month, today.day - daysAgo, h, m);
  // The same demo day as docs/screenshots/2026-12-10 (0.3.4), so the
  // voice frames sit on the Home the other frames show.
  final now = at(18, 9);
  String day(int daysAgo) {
    final d = at(12, 0, daysAgo);
    return '${kWeekdayNamesShort[d.weekday - 1]}, ${monthShort(d.month)} ${d.day}';
  }

  String clock(int h, int m) {
    final hh = h % 12 == 0 ? 12 : h % 12;
    return '$hh:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
  }

  String when(int h, int m, [int? h2, int? m2]) =>
      '${day(0)}, ${clock(h, m)}${h2 == null ? '' : ' – ${clock(h2, m2!)}'}';

  late _Voice voice;

  Future<void> frames(WidgetTester tester, [int ms = 1200]) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  var n = 0;
  Future<void> shot(WidgetTester tester, String name) async {
    await frames(tester, 400);
    await binding.takeScreenshot('${(++n).toString().padLeft(2, '0')}_$name');
  }

  MoneyEntry spend(String id, int pesos, String cat, String what, int daysAgo,
          [int h = 12, String type = 'expense']) =>
      MoneyEntry(
        id: id,
        amount: pesos * 100,
        category: cat,
        note: what,
        date: at(h, 0, daysAgo),
        type: type,
        currency: 'PHP',
      );

  // November, for the Advanced dashboard's "Spending down" chip: it
  // compares Dec 1–11 with Nov 1–11. ₱8,210 against December's ₱5,090.
  // All before the Nov 30 payday, so the cutoff numbers don't move.
  Note november() => Note(
        id: 'nov',
        title: 'Nov 2026',
        content: '',
        tags: const ['finance'],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          spend('n1', 2150, 'Groceries', 'Puregold', 40, 11),
          spend('n2', 340, 'Transport', 'Grab', 38, 8),
          spend('n3', 520, 'Food', 'Jollibee', 37, 13),
          spend('n4', 1890, 'Shopping', 'Shopee', 35, 21),
          spend('n5', 2100, 'Bills', 'Meralco', 34, 10),
          spend('n6', 1210, 'Food', 'Samgyup with the barkada', 32, 20),
        ],
        updatedAt: now.subtract(const Duration(days: 30)),
      );

  Future<void> launch(WidgetTester tester,
      {required String tab,
      required String mode,
      bool advanced = false}) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'updates_seen_build_v1': 9999,
      'dock_swipe_hint_seen_v1': true,
      'dock_swipe_hint_first_v1': 0,
      'payday_card_seen_v1': 0,
      'theme_mode_v1': mode,
      'payday_v1': '{"days":[15,30]}',
      'cutoff_budget_v1': '{"amount":1000000,"currency":"PHP"}',
      'shell_state_v1': advanced
          ? '{"filter":"$tab","tab":"$tab","financeMode":"advanced",'
              '"financePeriod":"month"}'
          : '{"filter":"$tab","tab":"$tab"}',
      if (advanced)
        'budgets_v1': '[{"id":"b1","category":"Food","limit":400000,"currency":"PHP","period":"month"},'
            '{"id":"b2","category":"Transport","limit":100000,"currency":"PHP","period":"month"}]',
    });
    await NoteStorage().save([
      Note(
        id: 'today',
        title: 'Today',
        content:
            '- [ ] Call the dentist — ${when(14, 0, 14, 30)}\n'
            '- [ ] Pick up Mia from ballet — ${when(17, 30, 18, 0)}\n'
            '  - [ ] Bring her water bottle\n'
            '  - [ ] Ask about the recital fee\n'
            '- [ ] Read to the kids — ${when(20, 0)}\n',
        tags: const ['todo', 'voice'],
        type: 'todo',
        updatedAt: now.subtract(const Duration(hours: 1)),
      ),
      Note(
        id: 'errands',
        title: 'Errands',
        content:
            '- [ ] Pay Meralco — ${day(1)}\n'
            '- [ ] Buy eggs\n'
            '- [x] Take the bins out\n',
        tags: const ['todo'],
        type: 'todo',
        updatedAt: now.subtract(const Duration(hours: 3)),
      ),
      Note(
        id: 'supplier',
        title: 'Notes from the supplier call',
        content: 'They can deliver the chairs by the 20th. Price holds if we '
            'confirm this week. Ask about the extra cushions.',
        tags: const ['voice'],
        updatedAt: now.subtract(const Duration(hours: 2)),
      ),
      Note(
        id: 'money',
        title: 'Dec 2026',
        content: '',
        tags: const ['finance'],
        type: 'expense',
        currency: 'PHP',
        amounts: [
          spend('s1', 421, 'Food', 'Jollibee', 9, 13),
          spend('s2', 299, 'Bills', 'Globe load', 9, 10),
          spend('s3', 220, 'Transport', 'Grab', 8, 8),
          spend('s4', 1240, 'Groceries', 'Puregold', 7, 11),
          spend('s5', 465, 'Food', 'Foodpanda', 6, 19),
          spend('s6', 620, 'Health', 'Mercury Drug', 5, 15),
          spend('s7', 160, 'Food', 'Coffee', 5, 9),
          spend('s8', 1235, 'Food', 'Dinner with the barkada', 4, 20),
          spend('s9', 160, 'Food', 'Coffee', 0, 9),
          spend('s10', 270, 'Food', 'Lunch', 0, 12),
        ],
        updatedAt: now.subtract(const Duration(hours: 5)),
      ),
      Note(
        id: 'garden',
        title: 'Garden plan',
        content: 'Tomatoes along the back fence, herbs in the raised bed by '
            'the door, and move the compost to the shady corner.',
        tags: const [],
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      if (advanced) november(),
    ]);
    await ThemeController.create();
    await tester.pumpWidget(const MainApp());
    await frames(tester, 2500);
  }

  setUp(() {
    HomeScreen.clock = () => now;
    voice = _Voice();
    VoiceMemo.isSupported = () => true;
    VoiceMemo.createTranscriber = () => voice;
  });
  tearDown(() {
    HomeScreen.clock = DateTime.now;
    VoiceMemo.reset();
  });

  // Home through the day: mid-afternoon, and the evening wind-down.
  for (final (h, m) in [(15, 0), (20, 30)]) {
    testWidgets('dark: home at $h:$m', (tester) async {
      HomeScreen.clock = () => at(h, m);
      await launch(tester, tab: 'home', mode: 'dark');
      await shot(tester, 'dark_home_$h${m.toString().padLeft(2, '0')}');
    });
  }

  for (final mode in ['light', 'dark']) {
    testWidgets('$mode: screens', (tester) async {
      await launch(tester, tab: 'home', mode: mode);
      await shot(tester, '${mode}_home');

      await tester.tap(find.byTooltip('Create'));
      await frames(tester, 700);
      await shot(tester, '${mode}_menu');
      await tester.tap(find.text('Task'));
      await frames(tester, 700);
      await tester.enterText(
        find.widgetWithText(TextField, 'What’s on your mind?'),
        'grab 180',
      );
      await shot(tester, '${mode}_capture');
      await tester.tap(find.byTooltip('Log money'));
      await frames(tester, 900);
      await shot(tester, '${mode}_logged');
    });

    testWidgets('$mode: voice', (tester) async {
      await launch(tester, tab: 'home', mode: mode);
      final hold = await tester.startGesture(
        tester.getCenter(find.byTooltip('Create')),
      );
      await tester.pump();
      await frames(tester, 700);
      await hold.up();
      await frames(tester, 1200);
      voice.say('Paid 180 for Grab, then lunch 250, then kape 140');
      await frames(tester, 1500);
      await shot(tester, '${mode}_listening');
      await tester.tap(find.byTooltip('Done'));
      await frames(tester, 1800);
      await shot(tester, '${mode}_review');
    });

    testWidgets('$mode: voice lunch', (tester) async {
      await launch(tester, tab: 'home', mode: mode);
      final hold = await tester.startGesture(
        tester.getCenter(find.byTooltip('Create')),
      );
      await tester.pump();
      await frames(tester, 700);
      await hold.up();
      await frames(tester, 1200);
      voice.say('Lunch sa carinderia, 270');
      await frames(tester, 1500);
      await shot(tester, '${mode}_listening_lunch');
    });

    testWidgets('$mode: voice tasks', (tester) async {
      await launch(tester, tab: 'home', mode: mode);
      final hold = await tester.startGesture(
        tester.getCenter(find.byTooltip('Create')),
      );
      await tester.pump();
      await frames(tester, 700);
      await hold.up();
      await frames(tester, 1200);
      voice.say('Remind me to call Ate Joy bukas at 4, then Grab papunta '
          'office 180, tapos lunch 250');
      await frames(tester, 1500);
      await shot(tester, '${mode}_listening_tasks');
      await tester.tap(find.byTooltip('Done'));
      await frames(tester, 1800);
      await shot(tester, '${mode}_review_tasks');
    });

    for (final tab in ['finance', 'tasks', 'notes']) {
      testWidgets('$mode: $tab', (tester) async {
        await launch(tester, tab: tab, mode: mode);
        await shot(tester, '${mode}_$tab');
        if (tab == 'notes') {
          await tester.tap(find.text('Today').first);
          await frames(tester, 1500);
          await shot(tester, '${mode}_note');
        }
      });
    }
  }

  // Finance, Tasks and Notes frames (dark only). Numbered after the rest,
  // so the shots above keep their numbers.
  testWidgets('dark: finance advanced', (tester) async {
    await launch(tester, tab: 'finance', mode: 'dark', advanced: true);
    await shot(tester, 'dark_finance_advanced');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await frames(tester, 900);
    await shot(tester, 'dark_finance_advanced_more');
  });

  testWidgets('dark: finance categories', (tester) async {
    await launch(tester, tab: 'finance', mode: 'dark', advanced: true);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -380));
    await frames(tester, 900);
    await shot(tester, 'dark_finance_categories');
  });

  // A plain voice note: no tasks, no money, so it stays a note.
  testWidgets('dark: voice note', (tester) async {
    await launch(tester, tab: 'home', mode: 'dark');
    final hold = await tester.startGesture(
      tester.getCenter(find.byTooltip('Create')),
    );
    await tester.pump();
    await frames(tester, 700);
    await hold.up();
    await frames(tester, 1200);
    voice.say('Supplier call. They can deliver the chairs by the 20th, and the '
        'price holds if we confirm this week. Extra cushions are possible too.');
    await frames(tester, 1500);
    await shot(tester, 'dark_listening_note');
    await tester.tap(find.byTooltip('Done'));
    await frames(tester, 1800);
    await shot(tester, 'dark_review_note');
  });

  // A task caught mid-swipe, just past arming: right is Done, left is
  // Tomorrow. The drag starts at the row's far edge so the test harness's
  // pointer crosshair ends up off-screen.
  for (final (task, x, dx, name) in [
    ('Call the dentist', 380.0, 50.0, 'done'),
    ('Pay Meralco', 32.0, -44.0, 'tomorrow'),
  ]) {
    testWidgets('dark: swipe $name', (tester) async {
      await launch(tester, tab: 'tasks', mode: 'dark');
      final y = tester.getCenter(find.text(task).first).dy;
      final drag = await tester.startGesture(Offset(x, y));
      for (var i = 0; i < 3; i++) {
        await drag.moveBy(Offset(dx, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shot(tester, 'dark_swipe_$name');
      await drag.cancel();
    });
  }

  testWidgets('dark: money note', (tester) async {
    await launch(tester, tab: 'notes', mode: 'dark');
    await tester.tap(find.text('Dec 2026').first);
    await frames(tester, 1500);
    await shot(tester, 'dark_note_money');
  });
}
