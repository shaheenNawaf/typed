import 'package:flutter_test/flutter_test.dart';
import 'package:typed/voice/spend_parser.dart';
import 'package:typed/voice/typed_capture.dart';

/// Tuesday, 22 December 2026, 9 AM.
final _now = DateTime(2026, 12, 22, 9);

TypedCapture _guess(String line) => guessCapture(line, now: _now);

void main() {
  const lines = {
    CaptureKind.task: [
      'call mom tomorrow 3pm',
      'buy milk and call the bank',
      'dentist friday 2pm',
      'meeting at 3',
      'kape with jon bukas',
      'tawagan si mama bukas',
      'bumili ng gatas',
      'magbayad ng kuryente',
      'bilhin yung gamot',
      'kailangan ko tumawag sa bank',
      'tomorrow, I need to call mom',
      'pay meralco 1200 on friday',
      'netflix 549 on the 5th',
      'call 5551234',
      'birthday ni mama sa biyernes',
      'buy eggs\ncall the bank',
    ],
    CaptureKind.money: [
      'grab 180',
      'lunch 250 coffee 120',
      'got paid 15000',
      'bayad kuryente 1200',
      'bayad utang kay jon 500',
      'lunch 250 at 1pm',
      'paid 500 last friday',
      'bumili ako ng kape 120',
      '₱99 load',
    ],
    CaptureKind.both: [
      'lunch 250 and call the bank tomorrow',
      'grab 180, buy milk',
    ],
    CaptureKind.note: [
      'the meeting went well, they liked the new logo',
      'idea: put a widget on the lock screen',
      'netflix password is on the fridge',
      'utang ni jon 500',
      'jon owes me 500',
      'lunch with jon friday was great',
      'feeling tired today',
      'good morning',
      'bumili ako ng gatas',
      'is the bank open tomorrow?',
      'passport photos',
      'The trip was fun. We paid 500 for the boat and then buy souvenirs',
    ],
  };
  lines.forEach((kind, all) {
    for (final line in all) {
      test('"$line" is ${kind.name}', () => expect(_guess(line).kind, kind));
    }
  });

  test('a dated line keeps its day and time', () {
    final t = _guess('dentist friday 2pm').tasks.single;
    expect(t.line, 'Dentist — Fri, Dec 25, 2 PM');
  });

  test('a day said first lands on the task', () {
    final t = _guess('tomorrow, I need to call mom').tasks.single;
    expect(t.line, 'Call mom — Wed, Dec 23');
  });

  test('a day said first lands on every task', () {
    final tasks = _guess('tomorrow, I need to call mom and buy milk').tasks;
    expect(tasks.map((t) => t.line), [
      'Call mom — Wed, Dec 23',
      'Buy milk — Wed, Dec 23',
    ]);
  });

  test('both halves of a mixed line are kept', () {
    final g = _guess('lunch 250 and call the bank tomorrow');
    expect(g.spends.single.amount, '250');
    expect(g.besideMoney.single.line, 'Call the bank — Wed, Dec 23');
    // Money alone would drop the task, so it is not offered.
    expect(g.choices, isNot(contains(CaptureKind.money)));
  });

  test('money is only a choice when there is an amount', () {
    expect(_guess('passport photos').choices, [
      CaptureKind.task,
      CaptureKind.note,
    ]);
    expect(_guess('grab 180').choices, contains(CaptureKind.money));
  });

  test('a debt is not spending until it is paid', () {
    expect(parseSpends('utang ni jon 500'), isEmpty);
    expect(parseSpends('bayad utang 500').single.amount, '500');
  });
}
