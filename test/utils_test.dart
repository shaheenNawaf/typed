import 'package:flutter_test/flutter_test.dart';
import 'package:typed/home/spent_today.dart';
import 'package:typed/home/today_plan.dart';
import 'package:typed/models/budget.dart';
import 'package:typed/utils/onboarding.dart';
import 'package:typed/widgets/finance_dashboard.dart';
import 'package:typed/utils/backup.dart';
import 'package:typed/utils/id.dart';

void main() {
  group('generateId', () {
    test('starts with the given prefix', () {
      expect(generateId('n').startsWith('n'), isTrue);
      expect(generateId('m').startsWith('m'), isTrue);
      expect(generateId('b').startsWith('b'), isTrue);
    });

    test('produces unique ids across rapid calls', () {
      final ids = <String>{};
      for (var i = 0; i < 1000; i++) {
        ids.add(generateId('n'));
      }
      expect(ids.length, 1000);
    });

    test('produces unique ids across different prefixes', () {
      final a = generateId('n');
      final b = generateId('m');
      expect(a, isNot(equals(b)));
    });
  });

  group('csvEscape', () {
    test('leaves plain fields unchanged', () {
      expect(csvEscape('hello'), 'hello');
      expect(csvEscape(''), '');
      expect(csvEscape('with space'), 'with space');
    });

    test('wraps fields containing commas', () {
      expect(csvEscape('a,b'), '"a,b"');
    });

    test('doubles embedded quotes', () {
      expect(csvEscape('say "hi"'), '"say ""hi"""');
    });

    test('wraps fields containing newlines', () {
      expect(csvEscape('line1\nline2'), '"line1\nline2"');
    });
  });

  group('finance compatibility', () {
    test('old budgets receive safe currency and period defaults', () {
      final budget = Budget.fromJson({
        'id': 'b-old',
        'category': 'Food',
        'limit': 5000,
      });

      expect(budget.currency, 'PHP');
      expect(budget.period, 'month');
      expect(budget.toJson()['currency'], 'PHP');
      expect(budget.toJson()['period'], 'month');
    });

    test('finance summary exposes truthful per-currency net values', () {
      const summary = FinanceSummary(
        totalIncome: 100,
        totalExpense: 40,
        categories: [],
        recentEntries: [],
        entryCount: 2,
        dominantCurrency: 'PHP',
        incomeByCurrency: {'PHP': 100, 'USD': 20},
        expenseByCurrency: {'PHP': 40, 'USD': 5},
        hasMixedCurrencies: true,
        averageAvailable: true,
        noteIds: {'n1'},
      );

      expect(summary.netByCurrency['PHP'], 60);
      expect(summary.netByCurrency['USD'], 15);
      expect(summary.noteIds, contains('n1'));
    });
  });

  test('a first day starts with examples that show on Home', () {
    final at = DateTime(2026, 12, 10, 9, 20);
    final data = createOnboardingData(at: at, voice: true);
    final titles = data.notes.map((note) => note.title).toList();
    // One short guide, not five pages to read.
    expect(titles, containsAll(['Try these', kHowTypedWorksTitle]));
    expect(titles, isNot(contains('Using Notes')));

    final plan = buildTodayPlan(data.notes, at);
    // Up next in about two hours, for half an hour.
    expect(plan.focus?.text, 'Hold + and say what’s on your mind');
    expect(plan.focus?.timeLabel, '11:00 – 11:30 AM');
    final rest = plan.rest.map((i) => i.text).toList();
    expect(rest, contains('Swipe me right to finish'));
    expect(rest, contains('Swipe me left to move me to tomorrow'));
    final weekend = plan.rest.firstWhere((i) => i.text == 'Plan the weekend');
    expect(weekend.subtasks, hasLength(2));

    final spent = spentToday(data.notes, at);
    expect(spent.items.single.label, 'Lunch');
  });

  test('without voice the first example says to type', () {
    final at = DateTime(2026, 12, 10, 9, 20);
    final data = createOnboardingData(at: at, voice: false);
    expect(
      buildTodayPlan(data.notes, at).focus?.text,
      'Tap + and type what’s on your mind',
    );
    final guide = data.notes.firstWhere((n) => n.title == kHowTypedWorksTitle);
    expect(guide.content, contains('Type it'));
    expect(guide.content, isNot(contains('Hold +')));
  });

  test('without a + button there is no line that asks for one', () {
    final at = DateTime(2026, 12, 10, 9, 20);
    for (final voice in [true, false]) {
      final full = createStarterTasks(at, voice: voice).content.split('\n');
      final wide = createStarterTasks(at, voice: voice, capture: false);
      expect(wide.content.split('\n'), full.sublist(1));
      final data = createOnboardingData(at: at, voice: voice, capture: false);
      expect(data.notes.first.content.split('\n'), full.sublist(1));
    }
  });

  test('examples made late at night wait for tomorrow morning', () {
    final at = DateTime(2026, 12, 10, 23, 10);
    final starter = createStarterTasks(at, voice: true);
    final plan = buildTodayPlan([starter], at);
    expect(plan.dueToday, isEmpty);
    expect(plan.tomorrow.map((i) => i.text), contains('Plan the weekend'));
  });
}
