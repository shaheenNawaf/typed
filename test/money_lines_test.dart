import 'package:flutter_test/flutter_test.dart';
import 'package:typed/voice/typed_capture.dart';
import 'package:typed/voice/voice_shaper.dart';

/// Everyday money lines, as spoken or typed. Expected value per entry:
/// 'amount type category Note'; '?' skips the category, no note skips the
/// name, [] means no money at all.
final _now = DateTime(2026, 12, 22, 9);

const _lines = <String, Map<String, List<String>>>{
  'income': {
    'sahod 15000': ['15000 income Salary'],
    'sahod ko 15000': ['15000 income Salary'],
    'sumahod na ako 15000': ['15000 income Salary'],
    'nakuha ko na sahod ko 15000': ['15000 income Salary'],
    'natanggap ko sahod 15000': ['15000 income Salary'],
    'pumasok na yung sweldo 15000': ['15000 income Salary'],
    'sweldo 15000': ['15000 income Salary'],
    'suweldo 15000': ['15000 income Salary'],
    'sahod 15k': ['15000 income Salary'],
    'payday 15000': ['15000 income Salary'],
    'salary 15000': ['15000 income Salary'],
    'got paid 15000': ['15000 income Income'],
    '13th month 12000': ['12000 income Salary'],
    '13th month pay 12000': ['12000 income Salary'],
    'binigyan ako ni mama 500': ['500 income Income'],
    'bigay ni mama 500': ['500 income Income'],
    'nakatanggap ako ng 1000 kay tita': ['1000 income Income'],
    'binayaran ako ni joy 500': ['500 income Income'],
    'benta 300': ['300 income Income'],
    'naibenta ko yung sapatos 800': ['800 income Income'],
    'kinita ko 1200 sa raket': ['1200 income Income'],
    'aginaldo 500': ['500 income Income'],
    'cashback 50': ['50 income Income'],
    'refund 300 sa shopee': ['300 income Income'],
  },
  'run-on': {
    'grab 180 lunch 250': ['180 expense Transport', '250 expense Food'],
    'lunch 250 grab 180': ['250 expense Food', '180 expense Transport'],
    'kape 160 lunch 250': ['160 expense Food', '250 expense Food'],
    'grab 180 lunch 250 kape 160': ['180 expense Transport', '250 expense Food', '160 expense Food'],
    'kape 160 grab 180 lunch 250': ['160 expense Food', '180 expense Transport', '250 expense Food'],
    'kape 160 lunch 250 jeep 13': ['160 expense Food', '250 expense Food', '13 expense Pamasahe'],
    'lunch 250 pamasahe 26 kape 160 load 100': ['250 expense Food', '26 expense Pamasahe', '160 expense Food', '100 expense Load'],
    'lunch sa jollibee 250 grab pauwi 180': ['250 expense Food', '180 expense Transport'],
    '₱180 grab ₱250 lunch': ['180 expense Transport', '250 expense Food'],
    '180 grab 250 lunch': ['180 expense Transport', '250 expense Food'],
    'grab 180 pesos lunch 250 pesos': ['180 expense Transport', '250 expense Food'],
  },
  'joined': {
    'grab 180 then lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 tapos lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 tas lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 at lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 saka lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 and lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180, lunch 250': ['180 expense Transport', '250 expense Food'],
    'grab 180 then lunch 250 then kape 160': ['180 expense Transport', '250 expense Food', '160 expense Food'],
    'grab 180 then groceries 1,200': ['180 expense Transport', '1200 expense Groceries'],
    'grab 180 tapos groceries 1.5k': ['180 expense Transport', '1500 expense Groceries'],
    'grab 180 tapos ₱250 lunch': ['180 expense Transport', '250 expense Food'],
    'jeep 13 tapos jeep 13': ['13 expense Pamasahe', '13 expense Pamasahe'],
    'spent 180 on grab tapos 250 sa lunch': ['180 expense Transport', '250 expense Food'],
  },
  'tagalog': {
    'gumastos ako ng 250 sa lunch': ['250 expense Food Lunch'],
    'gumastos ako ng 250': ['250 expense Other'],
    'gastos ko 250 sa lunch': ['250 expense Food Lunch'],
    'nagastos ko 250 sa lunch kanina': ['250 expense Food Lunch'],
    'gumastos ako ng 180 sa grab tapos 250 sa lunch': ['180 expense Transport Grab', '250 expense Food Lunch'],
    'bumili ako ng kape 160': ['160 expense Food Kape'],
    'bumili ako ng kape sa starbucks 160': ['160 expense Food'],
    'bumili ako ng gatas at tinapay 180': ['180 expense Other'],
    'binili ko yung sapatos 1500 sa shopee': ['1500 expense Shopping'],
    'nagbayad ako ng meralco 2500': ['2500 expense Kuryente Meralco'],
    'nagbayad ako ng 2500 sa meralco': ['2500 expense Kuryente Meralco'],
    'binayaran ko yung meralco 2500 kanina': ['2500 expense Kuryente Meralco'],
    'nag grab ako 180': ['180 expense Transport'],
    'nag lunch ako 250': ['250 expense Food'],
    'nag lunch kami sa jollibee kanina 250': ['250 expense Food'],
    'kumain kami sa jollibee kanina 450': ['450 expense Food'],
    '250 sa lunch': ['250 expense Food Lunch'],
    '250 para sa lunch': ['250 expense Food Lunch'],
    'lunch ko kanina 250': ['250 expense Food Lunch'],
    'nagpa gas ako 500': ['500 expense Transport'],
    'nagpaload ako 100': ['100 expense Load'],
    'nag grocery ako kanina sa puregold 1200': ['1200 expense Groceries'],
    'nagpadala ako kay mama ng 1000': ['1000 expense Padala'],
    'nag gcash ako kay mama 1000': ['1000 expense Padala'],
  },
  'english': {
    'spent 250 on lunch at Jollibee': ['250 expense Food Lunch at Jollibee'],
    'I got lunch at jollibee for 250 pesos': ['250 expense Food'],
    'had lunch with joy at jollibee 250': ['250 expense Food'],
    'coffee this morning was 160': ['160 expense Food'],
    'grab home 180': ['180 expense Transport'],
    'took a grab to the office 180': ['180 expense Transport'],
  },
  'notmoney': {
    'buy 12 eggs': [],
    'grab 12 eggs': [],
    'grab 2 coffees': [],
    'grab 10 chairs for the event': [],
    'get 24 bottles of water': [],
    'order 15 burgers for the team': [],
    'utang ni joy 500': [],
    'meet at 10': [],
    'bus 21 leaves at 5': [],
    'sahod sa 15': [],
    'sahod na sa 30': [],
    'sahod on the 15th': [],
    'kailangan ko ng 500 para sa baon': [],
    'room 204': [],
    'remind me to pay meralco 2500': [],
  },
  'names-with-numbers': {
    '7-eleven 120': ['120 expense ?'],
    '7 eleven 120': ['120 expense ?'],
    'seven eleven 120': ['120 expense ?'],
  },
  'number-words': {
    'grab one eighty': ['180 expense Transport Grab'],
    'lunch two fifty': ['250 expense Food Lunch'],
    'one twenty five for kape': ['125 expense Food Kape'],
    'lunch two hundred fifty': ['250 expense Food Lunch'],
    'fifteen hundred for groceries': ['1500 expense Groceries Groceries'],
  },
  'traps': {
    'flight 512 gate 14 seat 22': [],
    'room 204 building 12 floor 15': [],
    'bumili ako ng 12 na itlog': [],
    'bumili ng 12 na itlog': [],
    'grab 180 chairs and 20 tables': [],
    'grab 12 eggs 96': ['96 expense ?'],
    'grab 100 cups 250': ['250 expense ?'],
    'babayaran ko si joy 500 bukas': [],
    'hindi ko pa nabayaran meralco 2500': [],
    'budget ko 500 sa lunch': [],
    'lunch 250 at jollibee': ['250 expense Food'],
    'binigyan ko si mama 500': ['500 expense ?'],
    'pinadalhan ko si mama 2000': ['2000 expense ?'],
  },
};

void main() {
  _lines.forEach((group_, lines) {
    group(group_, () {
      lines.forEach((line, want) {
        test('"$line"', () {
          final got = shapeVoiceMemo(line, now: _now).spends;
          expect(got.map((s) => s.amount), want.map((w) => w.split(' ')[0]));
          for (var i = 0; i < want.length; i++) {
            final w = want[i].split(' ');
            expect(got[i].type, w[1], reason: 'type');
            if (w[2] != '?') expect(got[i].category, w[2], reason: 'category');
            if (w.length > 3) {
              expect(got[i].note, w.sublist(3).join(' '), reason: 'name');
            }
          }
          // Typing must agree with voice.
          final typed = guessCapture(line, now: _now);
          final logs = typed.kind == CaptureKind.money ||
              typed.kind == CaptureKind.both;
          expect(logs, want.isNotEmpty, reason: 'typed as ${typed.kind.name}');
        });
      });
    });
  });

  // While someone is still talking, no card may be named after a joining
  // word ("For") or run two things together ("Grab then lunch").
  test('half-said sentences never show a wrong name', () {
    const joins = r'(?:for|on|then|tapos|tas|and|also|sa|ng)';
    final bad = RegExp('^$joins\$|\\s$joins\$|\\b(?:then|tapos|tas)\\b',
        caseSensitive: false);
    for (final said in [
      'spent 180 for grab then lunch 250 then kape 160',
      'gumastos ako ng 180 sa grab tapos 250 sa lunch',
      'remind me to pay meralco bukas, tapos grab 180',
    ]) {
      final words = said.split(' ');
      for (var i = 1; i <= words.length; i++) {
        final heard = words.take(i).join(' ');
        final d = shapeVoiceMemo(heard, now: _now);
        for (final name in [
          ...d.spends.map((s) => s.note),
          ...d.tasks.map((t) => t.text),
        ]) {
          expect(bad.hasMatch(name), isFalse, reason: '"$heard" → "$name"');
        }
      }
    }
  });
}
