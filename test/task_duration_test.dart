import 'package:flutter_test/flutter_test.dart';
import 'package:typed/utils/task_dates.dart';
import 'package:typed/voice/when_parser.dart';

void main() {
  final now = DateTime(2026, 12, 10, 9); // Thursday morning

  group('spoken lengths', () {
    test('"2 to 3 pm" is 2 PM for an hour', () {
      final m = parseSpokenWhen('call the bank 2 to 3 pm', now)!;
      expect(m.text, 'call the bank');
      expect(m.when.hour, 14);
      expect(m.when.minutes, 60);
    });

    test('"2-3pm" reads the start before the time', () {
      final m = parseSpokenWhen('dentist 2-3pm', now)!;
      expect(m.text, 'dentist');
      expect((m.when.hour, m.when.minute, m.when.minutes), (14, 0, 60));
    });

    test('"at 5:30 pm until 6" ends at six', () {
      final m = parseSpokenWhen('pick up Mia at 5:30 pm until 6', now)!;
      expect(m.text, 'pick up Mia');
      expect((m.when.hour, m.when.minute, m.when.minutes), (17, 30, 30));
    });

    test('"11-1pm" starts in the morning', () {
      final m = parseSpokenWhen('workshop 11-1pm', now)!;
      expect((m.when.hour, m.when.minutes), (11, 120));
    });

    test('"for 30 minutes" and "for an hour" after a time', () {
      expect(parseSpokenWhen('run at 6 pm for 30 minutes', now)!.when.minutes,
          30);
      final m = parseSpokenWhen('call Ate Joy at 4 pm for an hour', now)!;
      expect(m.when.minutes, 60);
      expect(m.text, 'call Ate Joy');
    });

    test('no time, no length', () {
      expect(parseSpokenWhen('read for an hour tomorrow', now)!.when.minutes,
          isNull);
      expect(parseSpokenWhen('call mom at 3 pm', now)!.when.minutes, isNull);
    });
  });

  group('stored labels', () {
    test('a length round-trips through the line', () {
      final when = SpokenWhen(DateTime(2026, 12, 10),
          hour: 14, minute: 0, minutes: 30);
      expect(when.label, 'Thu, Dec 10, 2 PM – 2:30 PM');
      final back = parseTaskLabel(when.label, now)!;
      expect((back.hour, back.minute, back.minutes), (14, 0, 30));
    });

    test('old labels still read, with no length', () {
      final back = parseTaskLabel('Thu, Dec 10, 2 PM', now)!;
      expect(back.minutes, isNull);
      expect(parseTaskLabel('Thu, Dec 10, evening', now)!.partOfDay,
          'evening');
    });

    test('splitTaskDate keeps the text and reads the range', () {
      final s = splitTaskDate('Dentist — Thu, Dec 10, 2 PM – 3 PM', now);
      expect(s.text, 'Dentist');
      expect(s.when!.minutes, 60);
      expect(stripTaskDate('Dentist — Thu, Dec 10, 2 PM – 3 PM'), 'Dentist');
    });

    test('moving to tomorrow keeps the length', () {
      final w = SpokenWhen(DateTime(2026, 12, 10), hour: 14, minutes: 45);
      expect(moveToDay(w, DateTime(2026, 12, 11)).minutes, 45);
    });
  });

  test('clockRange drops a shared AM/PM', () {
    expect(clockRange(SpokenWhen(DateTime(2026, 12, 10),
        hour: 14, minute: 0, minutes: 30)), '2:00 – 2:30 PM');
    expect(clockRange(SpokenWhen(DateTime(2026, 12, 10),
        hour: 11, minute: 30, minutes: 60)), '11:30 AM – 12:30 PM');
    expect(clockRange(SpokenWhen(DateTime(2026, 12, 10), hour: 9)), '9:00 AM');
  });
}
