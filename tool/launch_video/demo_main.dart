// Launch video: the real app on the store-shot demo day, with a scripted
// transcriber so a browser can be screen-recorded saying a voice memo.
// Everything on screen is the real app; only the microphone is replaced
// (on the web the parsing is the rules tier, as without the voice model).
//
//   flutter build web --release -t tool/launch_video/demo_main.dart
//   node tool/launch_video/record.mjs
//
// The page exposes window.typedSay(word) to "speak" one word at a time, and
// window.typedClock(days, hour, minute) to move Home's clock (the endings
// fast-forward the day); the recorder moves the page's Date along with it.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/habits/goal.dart';
import 'package:typed/habits/habit.dart';
import 'package:typed/habits/habit_book.dart';
import 'package:typed/habits/habit_dates.dart';
import 'package:typed/habits/habit_storage.dart';
import 'package:typed/main.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/theme_controller.dart';
import 'package:typed/utils/date_format.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/voice/llm_shaper.dart';
import 'package:typed/voice/transcriber.dart';

/// Words arrive like live recognition; the level meter moves while
/// "speaking" and settles to room noise in the pauses.
class _ScriptedVoice implements Transcriber {
  void Function(String)? _onText;
  Timer? _levels;
  String _text = '';
  DateTime _lastWord = DateTime(0);
  final _rnd = Random(7);

  void say(String word) {
    _text = [_text, word].where((s) => s.isNotEmpty).join(' ');
    _lastWord = DateTime.now();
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
    _levels?.cancel();
    _levels = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final talking =
          DateTime.now().difference(_lastWord) < const Duration(milliseconds: 380);
      onLevel?.call(talking
          ? 0.35 + _rnd.nextDouble() * 0.6
          : 0.02 + _rnd.nextDouble() * 0.06);
    });
  }

  @override
  Future<String> stop() async {
    _levels?.cancel();
    return _text;
  }

  @override
  Future<void> cancel() async => _levels?.cancel();
}

@JS('typedSay')
external set _typedSay(JSFunction f);

@JS('typedReady')
external set _typedReady(bool ready);

@JS('typedClock')
external set _typedClock(JSFunction f);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Semantics on, so the recorder can find buttons by their labels.
  SemanticsBinding.instance.ensureSemantics();

  final today = DateTime.now();
  DateTime at(int h, int m, [int daysAgo = 0]) =>
      DateTime(today.year, today.month, today.day - daysAgo, h, m);
  final now = at(12, 40);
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

  MoneyEntry spend(String id, int pesos, String cat, String what, int daysAgo,
          [int h = 12]) =>
      MoneyEntry(
        id: id,
        amount: pesos * 100,
        category: cat,
        note: what,
        date: at(h, 0, daysAgo),
        type: 'expense',
        currency: 'PHP',
      );

  // ?scene=money: the "Saan napunta?" ad. Its memo ("Paid 180 for Grab, then
  // lunch 250, then kape 140") brings the month to the store shots' figures:
  // ₱5,090 spent, Food 53% ₱2,711, ₱1,228 a day with 4 days to payday, and
  // the Food budget at 68%. Finance opens on Advanced, Month. Items have
  // generic names (no shop brands on screen).
  final money = const ['money', 'loopsay', 'looptype', 'loopllm']
      .contains(Uri.base.queryParameters['scene']); // loopsay, looptype: the loops set's takes, same set-up
  // ?scene=loopnote&raw=0|1: the loops set. One note, Groceries, open in the
  // editor: raw=0 formatted (heading, bullets, checkbox, highlight), raw=1 the
  // same lines as plain text with the markers typed out.
  final loopNote = Uri.base.queryParameters['scene'] == 'loopnote';
  final rawNote = Uri.base.queryParameters['raw'] == '1';
  SharedPreferences.setMockInitialValues({
    'onboarded_v1': true,
    'onboarding_flow_complete_v1': true,
    'updates_seen_build_v1': 9999,
    'dock_swipe_hint_seen_v1': true,
    'dock_swipe_hint_first_v1': 0,
    'payday_card_seen_v1': 0,
    'theme_mode_v1': Uri.base.queryParameters['mode'] ?? 'dark',
    'payday_v1': '{"days":[15,30]}',
    'cutoff_budget_v1': '{"amount":1000000,"currency":"PHP"}',
    'shell_state_v1': money
        ? '{"filter":"home","tab":"home","financeMode":"advanced","financePeriod":"month"}'
        : loopNote
            ? '{"noteId":"groceries","showEditor":true,"filter":"home","tab":"home"}'
            : '{"filter":"home","tab":"home"}',
    if (money)
      'budgets_v1':
          '[{"id":"b1","category":"Food","limit":400000,"currency":"PHP","period":"month"},'
              '{"id":"b2","category":"Transport","limit":100000,"currency":"PHP","period":"month"}]',
  });
  List<Map<String, dynamic>> loopNoteDoc() => rawNote
      ? [
          for (final l in const [
            '# Groceries',
            '- eggs',
            '- gatas',
            '- pandesal',
            '- kape',
            'pandesal, sale today',
            '# Bayarin',
            '[ ] bayad Meralco',
            '[x] load ni Mama',
            '[ ] tuition, due Friday',
          ])
            {'insert': '$l\n'},
        ]
      : [
          {'insert': 'Groceries'},
          {'insert': '\n', 'attributes': {'header': 1}},
          for (final it in const ['eggs', 'gatas', 'pandesal', 'kape']) ...[
            {'insert': it},
            {'insert': '\n', 'attributes': {'list': 'bullet'}},
          ],
          {'insert': 'pandesal, '},
          {'insert': 'sale', 'attributes': {'background': 'highlight'}},
          {'insert': ' today\n'},
          {'insert': 'Bayarin'},
          {'insert': '\n', 'attributes': {'header': 1}},
          {'insert': 'bayad Meralco'},
          {'insert': '\n', 'attributes': {'list': 'unchecked'}},
          {'insert': 'load ni Mama'},
          {'insert': '\n', 'attributes': {'list': 'checked'}},
          {'insert': 'tuition, due Friday'},
          {'insert': '\n', 'attributes': {'list': 'unchecked'}},
        ];
  await NoteStorage().save([
    if (loopNote)
      Note(
        id: 'groceries',
        title: 'Groceries',
        content: '',
        doc: loopNoteDoc(),
        tags: const [],
        updatedAt: now.subtract(const Duration(minutes: 20)),
      ),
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
      content: '- [ ] Buy eggs\n- [x] Take the bins out\n',
      tags: const ['todo'],
      type: 'todo',
      updatedAt: now.subtract(const Duration(hours: 3)),
    ),
    Note(
      id: 'money',
      title: '${monthShort(today.month)} ${today.year}',
      content: '',
      tags: const ['finance'],
      type: 'expense',
      currency: 'PHP',
      amounts: money ? [
        spend('s1', 301, 'Food', 'Lunch out', 9, 13),
        spend('s2', 299, 'Bills', 'Phone load', 9, 10),
        spend('s3', 40, 'Transport', 'Jeep', 8, 8),
        spend('s4', 1240, 'Groceries', 'Groceries', 7, 11),
        spend('s5', 465, 'Food', 'Food delivery', 6, 19),
        spend('s6', 620, 'Health', 'Pharmacy', 5, 15),
        spend('s7', 160, 'Food', 'Coffee', 5, 9),
        spend('s8', 1235, 'Food', 'Dinner with the barkada', 4, 20),
        spend('s9', 160, 'Food', 'Coffee', 0, 9),
      ] : [
        spend('s1', 421, 'Food', 'Jollibee', 9, 13),
        spend('s2', 299, 'Bills', 'Globe load', 9, 10),
        spend('s3', 220, 'Transport', 'Grab', 8, 8),
        spend('s4', 1240, 'Groceries', 'Puregold', 7, 11),
        spend('s5', 465, 'Food', 'Foodpanda', 6, 19),
        spend('s6', 620, 'Health', 'Mercury Drug', 5, 15),
        spend('s7', 160, 'Food', 'Coffee', 5, 9),
        spend('s8', 1235, 'Food', 'Dinner with the barkada', 4, 20),
        spend('s9', 160, 'Food', 'Coffee', 0, 9),
      ],
      updatedAt: now.subtract(const Duration(hours: 5)),
    ),
  ]);

  // ?scene=habits: the four habits of the approved screens, this week's days
  // and all.
  if (Uri.base.queryParameters['scene'] == 'habits') {
    final t = epochDayOf(today);
    final book = HabitBook();
    Habit habit(String name, int since, Set<int> missed,
            {String cue = '', int target = 1, String time = ''}) =>
        book.create(
          name: name,
          cue: cue,
          target: target,
          unit: target > 1 ? 'glasses' : '',
          remindTimes: [if (time.isNotEmpty) time],
          today: t - since,
        )..days.addAll({
            for (var d = since; d > 0; d--)
              if (!missed.contains(d)) t - d: HabitDay(amount: target),
          });
    final read = habit('Read 10 pages', 40, {13, 14, 30},
        cue: 'dinner', time: '21:30');
    book
      ..setNote(read, t - 1, 'Only 6 pages, still counts.')
      ..setNote(read, t - 4, 'On the train home.')
      ..goals.add(Goal(
        id: 'demo-goal',
        title: 'Read 24 books',
        verb: 'Read',
        unit: 'books',
        color: 'teal',
        horizon: TimeHorizon.yearly,
        targetValue: 24,
        currentValue: 15,
        createdAt: epochDayOf(DateTime(today.year)),
      ))
      ..answerCheck(read, t - 26, 3)
      ..answerCheck(read, t - 12, 5);
    habit('Drink water', 20, {5, 6}, target: 8).days[t] =
        const HabitDay(amount: 3);
    final stretch =
        habit('Stretch for 5 minutes', 10, {2}, cue: 'on waking');
    stretch.days[t] = const HabitDay();
    book.goals.add(Goal(
      id: 'demo-goal-2',
      title: 'Stretch 30 days',
      verb: 'Stretch',
      unit: 'days',
      targetValue: 30,
      currentValue: 10,
      habitId: stretch.id,
      createdAt: t - 10,
      due: t + 20,
    ));
    book.create(
      name: 'Gym',
      frequency: HabitFrequency.xPerWeek,
      today: t - 30,
    ).days.addAll({
      for (final d in const [2, 4, 7, 9, 11]) t - d: const HabitDay(),
    });
    // ?week=full: the days to Sunday as well, and tasks done on them, for
    // Monday's look back (then typedClock(3, 9, 0)).
    if (Uri.base.queryParameters['week'] == 'full') {
      for (final h in book.habits.where((h) => !h.isWeekly)) {
        for (var d = 0; d < 3; d++) {
          h.days[t + d] = HabitDay(amount: h.goal);
        }
      }
      const done = [2, 3, 1, 4, 2, 2, 0];
      await (await SharedPreferences.getInstance()).setString(
        'done_log_v1',
        '{${[for (var i = 0; i < 7; i++) '"${t - 4 + i}":${done[i]}'].join(',')}}',
      );
    }
    await HabitStorage().save(book);
  }

  final voice = _ScriptedVoice();
  var homeNow = now;
  HomeScreen.clock = () => homeNow;
  _typedClock = ((JSNumber days, JSNumber h, JSNumber m) {
    homeNow = DateTime(today.year, today.month, today.day + days.toDartInt,
        h.toDartInt, m.toDartInt);
    // Hours pass: any snackbar, and the ones queued behind it, is long gone.
    void clearSnackBars(Element e) {
      if (e is StatefulElement && e.state is ScaffoldMessengerState) {
        (e.state as ScaffoldMessengerState).clearSnackBars();
      }
      e.visitChildren(clearSnackBars);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(clearSnackBars);
    // Home has no clock tick of its own: rebuild everything once.
    WidgetsBinding.instance.reassembleApplication();
  }).toJS;
  VoiceMemo.isSupported = () => true;
  VoiceMemo.createTranscriber = () => voice;
  // ?scene=loopllm: the on-device model tier. The browser can't run the model,
  // so this replays the shipped model's real output (voice-shaper-v3.gguf, the
  // app's own prompt and grammar, greedy) for the scene's memo through the
  // app's own draftFromModelJson. Never change a word of it.
  if (Uri.base.queryParameters['scene'] == 'loopllm') {
    VoiceMemo.refine = (transcript) async {
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      return draftFromModelJson(
        '{"kind": "todo", "title": "To-do", "tasks": [{"text": "Buy cat food", "when": ""}, {"text": "Book the flight home", "when": "tonight"}, {"text": "Fix the leaking sink", "when": ""}], "note": ""}',
        transcript,
        now: now,
      );
    };
  }
  _typedSay = ((JSString word) => voice.say(word.toDart)).toJS;

  await ThemeController.create();
  // Semantics on the web turns on accessible navigation, which keeps every
  // snackbar with an Undo up for good; on a phone they time out.
  runApp(Builder(
    builder: (context) => MediaQuery(
      data: MediaQueryData.fromView(View.of(context))
          .copyWith(accessibleNavigation: false),
      child: const MainApp(),
    ),
  ));
  _typedReady = true;
}
