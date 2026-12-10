import 'package:flutter_test/flutter_test.dart';
import 'package:typed/voice/voice_highlight.dart';

void main() {
  String marked(String text, VoiceMark mark) => voiceHighlights(text)
      .where((s) => s.mark == mark)
      .map((s) => text.substring(s.start, s.end))
      .join('|');

  test('money said with a currency or after a spend word lights up', () {
    expect(marked('spent 250 on lunch', VoiceMark.money), '250');
    expect(
      marked('coffee ₱160 and grab 180 pesos', VoiceMark.money),
      '₱160|180 pesos',
    );
    expect(marked('paid 1,200 for the bill', VoiceMark.money), '1,200');
  });

  test('clock times and counts are not money', () {
    expect(marked('call at 9:15 tomorrow', VoiceMark.money), '');
    expect(marked('buy 2 eggs', VoiceMark.money), '');
  });

  test('task cues and spoken days and times light up in the accent', () {
    expect(
      marked('new task call the bank tomorrow at 3 pm', VoiceMark.task),
      'new task|tomorrow|at 3 pm',
    );
    expect(
      marked('remind me to pay Meralco on Friday', VoiceMark.task),
      'remind me to|on Friday',
    );
  });

  test('runs never overlap', () {
    final spans = voiceHighlights('spent 250 pesos tomorrow at 3 pm');
    for (var i = 1; i < spans.length; i++) {
      expect(spans[i].start, greaterThanOrEqualTo(spans[i - 1].end));
    }
  });
}
