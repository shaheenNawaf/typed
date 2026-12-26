import 'package:flutter_test/flutter_test.dart';
import 'package:typed/voice/spend_parser.dart';
import 'package:typed/voice/voice_shaper.dart';

void main() {
  group('amounts', () {
    test('spent N on X', () {
      final s = parseSpends('spent 250 on lunch at Jollibee');
      expect(s, hasLength(1));
      expect(s.single.amount, '250');
      expect(s.single.note, 'Lunch at Jollibee');
      expect(s.single.category, 'Food');
      expect(s.single.type, 'expense');
    });

    test('currency symbols, words and thousands separators', () {
      expect(parseSpends('₱1,200 for the electric bill').single.amount, '1200');
      expect(parseSpends('paid 99.50 pesos for load').single.amount, '99.50');
      expect(parseSpends('grab 180').single.category, 'Transport');
      expect(parseSpends('netflix 2k').single.amount, '2000');
    });

    test('each amount gets its own description, without the filler', () {
      // As the phone heard it: no punctuation, two spends in one breath.
      final s = parseSpends(
        'hey so I like spent ₱250 for Food Panda earlier and I spent around '
        '₱465 for Chicken Pecho and Potato Corner',
      );
      expect(s.map((e) => e.amount), ['250', '465']);
      expect(s.map((e) => e.note), [
        'Food Panda',
        'Chicken Pecho and Potato Corner',
      ]);
      expect(s.map((e) => e.category), ['Food', 'Food']);
    });

    test('Tagalog food words are Food', () {
      expect(
        parseSpends('kape 140, merienda 85').map((e) => e.category),
        ['Food', 'Food'],
      );
    });

    test('lists of amounts split at commas or after each amount', () {
      expect(parseSpends('lunch 250, coffee 120').map((e) => e.note), [
        'Lunch',
        'Coffee',
      ]);
      expect(
        parseSpends('spent 250 on lunch, 120 on coffee').map((e) => e.note),
        ['Lunch', 'Coffee'],
      );
      expect(parseSpends('lunch 250 coffee 120').map((e) => e.note), [
        'Lunch',
        'Coffee',
      ]);
    });

    test('spoken numbers become digits', () {
      expect(wordsToDigits('two hundred fifty pesos'), '250 pesos');
      expect(wordsToDigits('fifteen hundred'), '1500');
      expect(wordsToDigits('three thousand and five'), '3005');
      expect(wordsToDigits('1.5k'), '1500');
      expect(wordsToDigits('a coffee and a cake'), 'a coffee and a cake');
      expect(
        parseSpends('spent two hundred fifty on coffee').single.amount,
        '250',
      );
    });

    test('income is recognised', () {
      final s = parseSpends('got paid 15000 salary').single;
      expect(s.type, 'income');
      expect(s.category, 'Salary');
      expect(
        parseSpends('sold my old phone for 3000').single.category,
        'Income',
      );
    });
  });

  group('not money', () {
    test('clock times and money that was not spent', () {
      expect(
        parseSpends('confirmation came through for the 14th at 9:15'),
        isEmpty,
      );
      expect(
        parseSpends("there's a field trip and they need 200 pesos and a slip"),
        isEmpty,
      );
      expect(parseSpends('I owe Sam 500'), isEmpty);
      // A spending word still makes it money.
      expect(
        parseSpends('I needed a charger so I bought one for 450'),
        hasLength(1),
      );
    });

    test('times, dates and counts are ignored', () {
      expect(parseSpends('call the dentist at 3 pm'), isEmpty);
      expect(parseSpends('meeting on the 15th'), isEmpty);
      expect(parseSpends('buy 2 eggs'), isEmpty);
      expect(parseSpends('jog for 30 minutes every morning'), isEmpty);
      expect(
        parseSpends('finish chapter 12 of the book tonight please'),
        isEmpty,
      );
    });

    test('a long clause with a bare number and no verb is not money', () {
      expect(
        parseSpends('there were 40 people at the talk about local first'),
        isEmpty,
      );
    });
  });

  test('longest category keyword wins', () {
    expect(categoryFor('paid the water bill'), 'Tubig');
    expect(categoryFor('paid the bill'), 'Bills');
    expect(categoryFor('random stuff'), 'Other');
  });

  group('shaper', () {
    final now = DateTime(2026, 10, 18, 12);
    VoiceDraft shape(String s) => shapeVoiceMemo(s, now: now);

    test('a money memo becomes an expense draft', () {
      final d = shape('Spent 250 on lunch. Grab home was 180.');
      expect(d.kind, VoiceKind.expense);
      expect(d.spends.map((s) => s.amount), ['250', '180']);
    });

    test('a rambling money memo gives clean entries', () {
      for (final said in [
        'Hey, so I like spent ₱250 for Food Panda earlier. And I spent around '
            '₱465 for Chicken Pecho and Potato Corner.',
        'hey so I like spent 250 pesos for food panda earlier and I spent '
            'around 465 for chicken pecho and potato corner',
      ]) {
        final d = shape(said);
        expect(d.kind, VoiceKind.expense, reason: said);
        expect(d.spends.map((s) => s.amount), ['250', '465'], reason: said);
        expect(d.spends.map((s) => s.note.toLowerCase()), [
          'food panda',
          'chicken pecho and potato corner',
        ], reason: said);
      }
    });

    test('tasks and money together: a list that keeps the money', () {
      final d = shape(
        'Remind me to call Ate Joy at 4, then I spent 180 on Grab, '
        'and 250 on lunch',
      );
      expect(d.kind, VoiceKind.todo);
      expect(d.tasks.map((t) => t.text), ['Call Ate Joy']);
      expect(d.spends.map((s) => s.amount), ['180', '250']);
      expect(d.spends.map((s) => s.category), ['Transport', 'Food']);
    });

    test('Taglish: "tapos" joins, and bare "thing amount" lists are money',
        () {
      final mixed = shape(
        'Remind me to call Ate Joy at 4, then Grab papunta office 180, '
        'tapos lunch 250',
      );
      expect(mixed.kind, VoiceKind.todo);
      expect(mixed.tasks.map((t) => t.text), ['Call Ate Joy']);
      expect(mixed.spends.map((s) => s.amount), ['180', '250']);

      final list = shape('Grab 180, lunch 250, kape 140');
      expect(list.kind, VoiceKind.expense);
      expect(list.spends.map((s) => s.note), ['Grab', 'Lunch', 'Kape']);
    });

    test('numbers that are not money do not split a clause', () {
      expect(
        shape('Meeting with Sam at 3, room 12 on the second floor').other,
        ['Meeting with Sam at 3, room 12 on the second floor.'],
      );
      expect(shape('Call mom at 4, then pick up the cake at 10').spends,
          isEmpty);
    });

    test('a list with a price in it stays a list', () {
      final d = shape('Buy eggs. Call mom. Remember to pay rent 8000.');
      expect(d.kind, VoiceKind.todo);
    });

    test('"new task" splits and forces tasks', () {
      final d = shape(
        'new task the quarterly report next task water the plants',
      );
      expect(d.kind, VoiceKind.todo);
      expect(d.taskLines, ['The quarterly report', 'Water the plants']);
    });

    test('"title is" names the draft and "make it a note" overrides', () {
      final d = shape(
        'Title is weekend plans. Buy eggs. Call mom. Make it a note.',
      );
      expect(d.title, 'Weekend plans');
      expect(d.kind, VoiceKind.note);
    });

    test('dated tasks keep a reminder time', () {
      final d = shape('Call the dentist tomorrow at 3.');
      final when = d.tasks.single.when!;
      expect(when.at, DateTime(2026, 10, 19, 15));
    });
  });
}
