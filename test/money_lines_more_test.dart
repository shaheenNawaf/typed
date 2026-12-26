import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/money_entry.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/cutoff.dart';
import 'package:typed/utils/note_storage.dart';
import 'package:typed/voice/spend_parser.dart';
import 'package:typed/voice/typed_capture.dart';
import 'package:typed/voice/voice_highlight.dart';
import 'package:typed/voice/voice_shaper.dart';
import 'package:typed/widgets/entry_sheet.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

/// Beyond test/money_lines_test.dart: the owner's decisions of 25 December
/// 2026, transfers, and lines the word lists were not written for. Same
/// format: 'amount type category Name'.
final _now = DateTime(2026, 12, 22, 9);

const _lines = <String, Map<String, List<String>>>{
  'bonus and allowance: income unless it names who it is for': {
    'bonus 5000': ['5000 income Income Bonus'],
    'dumating na yung bonus ko 5000': ['5000 income Income Bonus'],
    'bonus ng company 5000': ['5000 income Income'],
    'allowance 2000': ['2000 income Income Allowance'],
    'allowance from mama 2000': ['2000 income Income'],
    'allowance for december 2000': ['2000 income Income'],
    'allowance ni Joy 2000': ['2000 expense Other'],
    'allowance 2000 para kay Joy': ['2000 expense Other'],
    "Joy's allowance 2000": ['2000 expense Other'],
    'bonus ng staff 5000': ['5000 expense Other'],
    'bonus meal sa mcdo 120': ['120 expense Food'],
    'sahod ni yaya 6000': ['6000 expense Other'],
    'baon 200': ['200 expense Other Baon'],
  },
  'transfers': {
    'withdraw 2000': ['2000 transfer Transfer Withdraw'],
    'nag deposit ako 5000': ['5000 transfer Transfer Deposit'],
    'nag withdraw ako ng 2000 sa bdo': ['2000 transfer Transfer'],
    'cash in gcash 500': ['500 transfer Transfer Cash in gcash'],
    'transferred 5000 to savings': ['5000 transfer Transfer'],
    'withdraw 2000 tapos lunch 250': [
      '2000 transfer Transfer',
      '250 expense Food Lunch',
    ],
    // Paid to someone, or for the service: spending.
    'withdraw fee 18': ['18 expense ?'],
    'security deposit 10000': ['10000 expense ?'],
    'spent 500 from savings': ['500 expense ?'],
    'mag-withdraw ng 2000 bukas': [],
    'need to withdraw 2000': [],
  },
  'who paid whom': {
    'mama gave me 500': ['500 income Income Mama'],
    'joy paid me 500': ['500 income Income Joy'],
    'nagpadala sakin si ate ng 2000': ['2000 income Income Ate'],
    'binigay ko kay joy 500': ['500 expense Other Joy'],
    'bayad ni papa sa meralco 2500': ['2500 expense Kuryente'],
  },
  'lines nobody wrote a rule for': {
    'grab 180 haircut 250': ['180 expense Transport Grab', '250 expense Other Haircut'],
    'angkas 95 kape 85 ulam 120': ['95 expense Transport', '85 expense Food', '120 expense Food'],
    '180 sa grab 250 sa lunch 60 sa load': ['180 expense Transport Grab', '250 expense Food Lunch', '60 expense Load Load'],
    'lunch 250 sa jollibee kape 160': ['250 expense Food Lunch sa jollibee', '160 expense Food Kape'],
    'okay so kanina nag grab ako papuntang office 180 tapos lunch sa jollibee 250 tapos kape 140': [
      '180 expense Transport Grab papuntang office',
      '250 expense Food Lunch sa jollibee',
      '140 expense Food Kape',
    ],
    'lunch with joy at the new jollibee 250': ['250 expense Food'],
    'bumili ako ng gamot kanina sa mercury 340': ['340 expense Health Gamot sa mercury'],
    'bumili ako ng 100 load': ['100 expense Load Load'],
    'gumastos kami ng 3k sa grocery': ['3000 expense Groceries Grocery'],
    'nag jeep ako papuntang school 13': ['13 expense Pamasahe'],
    'grab 180 papunta office': ['180 expense Transport Grab papunta office'],
    'sweldo 15000 jeep 13': ['15000 income Salary', '13 expense Pamasahe'],
    'sahod 15 thousand': ['15000 income Salary Sahod'],
    'kape one sixty tapos lunch two fifty': ['160 expense Food Kape', '250 expense Food Lunch'],
    '7-eleven 120 tapos kape 60': ['120 expense ? 7-eleven', '60 expense Food Kape'],
  },
  'not money': {
    'grab 50 lunch boxes 5000': ['5000 expense ?'],
    'grab 50 eggs 400': ['400 expense ?'],
    'nag lunch kami ng 12 kanina': [],
    'nagbigay ako ng 12 regalo': [],
    'babayaran ko meralco 2500': [],
    'magbayad ng kuryente 2500': [],
    'hindi ako bumili ng kape 160': [],
    'gusto ko ng kape 160': [],
    'wala pang sahod 15000': [],
    'nakatipid ako ng 200': [],
    'sahod every 15 and 30': [],
    'wifi password is 12345678': [],
    'flight 512 gate 14': [],
    'the lunch menu has 14 dishes 22 drinks': [],
    'one two three': [],
    'we won 98 to 95': [],
    'grab 180 to 250': [],
  },
};

void main() {
  _lines.forEach((name, lines) {
    group(name, () {
      lines.forEach((line, want) {
        test('"$line"', () {
          final got = shapeVoiceMemo(line, now: _now).spends;
          expect(got.map((s) => s.amount), want.map((w) => w.split(' ')[0]));
          for (final (i, w) in want.map((w) => w.split(' ')).indexed) {
            expect(got[i].type, w[1], reason: 'type');
            if (w[2] != '?') expect(got[i].category, w[2]);
            if (w.length > 3) expect(got[i].note, w.sublist(3).join(' '));
          }
          expect(
            guessCapture(line, now: _now).kind == CaptureKind.money,
            want.isNotEmpty,
            reason: 'typed',
          );
          // Every saved amount lights up, and nothing else does.
          expect(
            voiceHighlights(line).where((s) => s.mark == VoiceMark.money),
            hasLength(want.length),
            reason: 'lit',
          );
        });
      });
    });
  });

  test('a task never swallows the money after it, or a loose "then"', () {
    final d = shapeVoiceMemo(
      'remind me to pay meralco bukas, tapos grab 180, lunch 250',
      now: _now,
    );
    expect(d.tasks.map((t) => t.text), ['Pay meralco']);
    expect(d.spends.map((s) => s.note), ['Grab', 'Lunch']);
    // Real words keep their "then" and "plus".
    expect(
      shapeVoiceMemo('renew disney plus', now: _now).tasks.single.text,
      'Renew disney plus',
    );
  });

  test('words after "then" wait while talking, and are kept at the end', () {
    const said = 'remind me to call mom then lunch with Joy';
    expect(
      shapeVoiceMemo(said, now: _now, talking: true).tasks.single.text,
      'Call mom',
    );
    expect(
      shapeVoiceMemo(said, now: _now).tasks.single.text,
      'Call mom then lunch with Joy',
    );
    final d = shapeVoiceMemo('spent 180 on grab then called mom', now: _now);
    expect(d.spends.single.note, 'Grab');
    expect(d.other, ['Called mom.']);
  });

  group('a transfer is listed but never counted', () {
    final today = DateTime.now();
    MoneyEntry entry(String id, int amount, String type) => MoneyEntry(
      id: id,
      amount: amount,
      category: type == 'transfer' ? 'Transfer' : 'Food',
      date: DateTime(today.year, today.month, today.day),
      note: id,
      type: type,
    );
    Note ledger() => Note(
      id: 'f',
      title: 'Daily expenses',
      content: '',
      tags: const ['finance'],
      type: 'expense',
      currency: 'PHP',
      amounts: [
        entry('Lunch', 25000, 'expense'),
        entry('Withdraw', 200000, 'transfer'),
      ],
    );

    test('not in the per-day card', () {
      final cutoff = Cutoff(
        DateTime(today.year, today.month, today.day - 3),
        DateTime(today.year, today.month, today.day + 10),
      );
      expect(cutoffMoney([ledger()], cutoff, null, today).spent, 25000);
    });

    test('not in the phone widget', () async {
      SharedPreferences.setMockInitialValues({});
      await NoteStorage().save([ledger()]);
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonDecode(prefs.getString('widget_finance_v1')!) as Map;
      expect(payload['expenseText'], contains('250'));
      expect(payload['balanceText'], contains('250'));
    });

    testWidgets('in Finance: a row with no sign, outside every total', (
      tester,
    ) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final channel in ['com.z4yed.typed/widget', 'flutter_timezone']) {
        messenger.setMockMethodCallHandler(
          MethodChannel(channel),
          (_) async => null,
        );
      }
      SharedPreferences.setMockInitialValues({
        'onboarded_v1': true,
        'onboarding_flow_complete_v1': true,
        'shell_state_v1': '{"filter":"finance","tab":"finance"}',
      });
      await NoteStorage().save([ledger()]);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 2000);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [kPalettes.first.light]),
          home: const HomeScreen(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      final shown = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((t) => t.text.toPlainText())
          .toList();
      expect(shown, contains('Withdraw'));
      expect(shown.where((t) => t.contains('2,000')), ['₱2,000.00']);
      expect(shown, contains('−₱250.00'));
      expect(shown.where((t) => t.contains('2,250')), isEmpty);
    });
  });

  test('switching a type refiles it, and back again', () {
    final s = parseSpends('sahod 15000').single;
    expect(s.switchedTo('expense').category, 'Other');
    expect(s.switchedTo('transfer').category, 'Transfer');
    expect(s.switchedTo('expense').switchedTo('income').category, 'Salary');
  });

  testWidgets('the typing sheet switches expense, income and transfer', (
    tester,
  ) async {
    final logged = <VoiceSpend>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [kPalettes.first.light]),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => TypeSheet.show(
              context,
              currencySymbol: '₱',
              onAddTasks: (_, _) {},
              onLogSpends: logged.addAll,
              onSaveNote: (_) {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'baon 200');
    await tester.pumpAndSettle();
    expect(find.text('Got it: 1 expense'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Expense, tap for income'));
    await tester.pumpAndSettle();
    expect(find.text('Got it: 1 income'), findsOneWidget);
    expect(find.text('Income · Today'), findsOneWidget);
    expect(find.text('+₱200'), findsOneWidget);

    // Typing on keeps the switch; the new entry has its own guess.
    await tester.enterText(find.byType(TextField), 'baon 200, lunch 250');
    await tester.pumpAndSettle();
    expect(find.text('Got it: 1 expense, 1 income'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Income, tap for transfer'));
    await tester.pumpAndSettle();
    expect(find.text('Got it: 1 expense, 1 transfer'), findsOneWidget);

    await tester.tap(find.byTooltip('Log money'));
    await tester.pumpAndSettle();
    expect(logged.map((s) => '${s.amount} ${s.type} ${s.category}'), [
      '200 transfer Transfer',
      '250 expense Food',
    ]);
  });

  testWidgets('an entry can be made a transfer by hand', (tester) async {
    final saved = <MoneyEntry>[];
    final used = <String>[];
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [kPalettes.first.light]),
        home: Scaffold(
          body: EntrySheet(
            onSave: saved.add,
            onCategoryUsed: used.add,
            currencySymbol: '₱',
            noteCurrency: 'PHP',
            noteType: 'expense',
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '2000');
    await tester.tap(find.text('Transfer'));
    await tester.pump();
    await tester.tap(find.text('Add Entry'));
    await tester.pump();
    expect(saved.single.type, 'transfer');
    expect(saved.single.category, 'Transfer');
    // Not offered later as something to spend on.
    expect(used, isEmpty);
  });
}
