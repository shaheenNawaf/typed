import 'package:flutter_test/flutter_test.dart';
import 'package:typed/voice/when_parser.dart';

void main() {
  // Monday, Oct 19 2026, 10:00.
  final now = DateTime(2026, 10, 19, 10);

  String? label(String s, [DateTime? at]) {
    final m = parseSpokenWhen(s, at ?? now);
    return m == null ? null : '${m.text} | ${m.when.label}';
  }

  test('relative days', () {
    expect(label('call the dentist tomorrow'),
        'call the dentist | Tue, Oct 20');
    expect(label('pay rent today'), 'pay rent | Mon, Oct 19');
    expect(label('book flights the day after tomorrow'),
        'book flights | Wed, Oct 21');
    expect(label('clean the garage this weekend'),
        'clean the garage | Sat, Oct 24');
    expect(label('renew the passport next week'),
        'renew the passport | Mon, Oct 26');
    expect(label('follow up in 3 days'), 'follow up | Thu, Oct 22');
    expect(label('check back in two weeks'), 'check back | Mon, Nov 2');
  });

  test('weekdays', () {
    expect(label('email Sam on Friday'), 'email Sam | Fri, Oct 23');
    expect(label('email Sam Friday'), 'email Sam | Fri, Oct 23');
    // Said on a Monday: "next Friday" skips the one later this week.
    expect(label('email Sam next Friday'), 'email Sam | Fri, Oct 30');
    // Said on a Sunday: the coming Friday is already next week's.
    final sunday = DateTime(2026, 10, 18, 9);
    expect(label('email Sam next Friday', sunday), 'email Sam | Fri, Oct 23');
    expect(label('water plants this Sunday', sunday),
        'water plants | Sun, Oct 18');
    expect(label('water plants Sunday', sunday), 'water plants | Sun, Oct 25');
  });

  test('dates', () {
    expect(label('dentist on October 30th'), 'dentist | Fri, Oct 30');
    expect(label('dentist on the 3rd of November'), 'dentist | Tue, Nov 3');
    // Already past this year: next year's.
    expect(label('renew the lease March 2'), 'renew the lease | Tue, Mar 2');
  });

  test('times', () {
    expect(label('call the bank tomorrow at 3'),
        'call the bank | Tue, Oct 20, 3 PM');
    expect(label('call the bank tomorrow at 9:30 am'),
        'call the bank | Tue, Oct 20, 9:30 AM');
    expect(label('meet Priya at noon'), 'meet Priya | Mon, Oct 19, 12 PM');
    expect(label('take the bins out tonight'),
        'take the bins out | Mon, Oct 19, tonight');
    expect(label('take the bins out tonight at 9'),
        'take the bins out | Mon, Oct 19, 9 PM');
    expect(label('run tomorrow morning'), 'run | Tue, Oct 20, morning');
    // A time already past today means tomorrow.
    expect(label('call mom at 8 am'), 'call mom | Tue, Oct 20, 8 AM');
    expect(label('call mom at 5'), 'call mom | Mon, Oct 19, 5 PM');
  });

  test('Taglish', () {
    expect(label('bayaran yung Meralco bukas'),
        'bayaran yung Meralco | Tue, Oct 20');
    expect(label('i-text si Mama mamayang gabi'),
        'i-text si Mama | Mon, Oct 19, tonight');
    expect(label('labahan ngayon'), 'labahan | Mon, Oct 19');
    expect(label('kunin yung package sa makalawa'),
        'kunin yung package | Wed, Oct 21');
    expect(label('dentist sa Biyernes'), 'dentist | Fri, Oct 23');
    expect(label('simba sa Linggo'), 'simba | Sun, Oct 25');
    expect(label('grocery ngayong Sabado'), 'grocery | Sat, Oct 24');
    expect(label('renew yung lisensya sa susunod na linggo'),
        'renew yung lisensya | Mon, Oct 26');
    expect(label('meeting bukas alas tres'),
        'meeting | Tue, Oct 20, 3 PM');
    expect(label('jogging bukas alas-singko ng umaga'),
        'jogging | Tue, Oct 20, 5 AM');
    expect(label('call kay Sir bukas alas 4 y medya'),
        'call kay Sir | Tue, Oct 20, 4:30 PM');
    expect(label('laba bukas ng umaga'), 'laba | Tue, Oct 20, morning');
    expect(label('lunch with Jen bukas ng tanghali'),
        'lunch with Jen | Tue, Oct 20, 12 PM');
  });

  test('Taglish words that are not dates', () {
    // "bukas" is also "open"; "linggo" alone is "week".
    expect(label('bukas ba yung pharmacy'), isNull);
    expect(label('isang linggo na yung ubo ko'), isNull);
    expect(label('magandang umaga'), isNull);
  });

  test('nothing to find', () {
    expect(label('buy eggs and bread'), isNull);
    expect(label('read chapter 3'), isNull);
    expect(label('it may rain'), isNull);
    expect(label('increase savings by 30 percent'), isNull);
    expect(label('meet at 30'), isNull);
  });
}
