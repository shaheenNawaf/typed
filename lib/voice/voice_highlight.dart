import 'when_parser.dart';

/// What a highlighted run of live transcript is.
enum VoiceMark { task, money }

/// One run of transcript to light up: [start] to [end] in the text.
typedef VoiceSpan = ({int start, int end, VoiceMark mark});

// Money said with a currency ("₱250", "250 pesos") or after a spend word
// ("spent 250", "paid 1,200"). Clock times ("9:15") and decimals are not.
final _money = RegExp(
  r"(?:(?:₱|php|\$|usd)\s?\d[\d,]*(?:\.\d{1,2})?k?\b"
  r"|(?<![\w.:])\d[\d,]*(?:\.\d{1,2})?k?\s?(?:pesos?|php|bucks|dollars?|usd)\b"
  r"|(?<=\b(?:spent|spend|paid|pay|cost|costs|bayad|gastos)\s(?:₱\s?)?)\d[\d,]*(?:\.\d{1,2})?k?(?![\d:])"
  // A bare amount ending its clause, as the shaper reads money ("Grab
  // papunta office 180, tapos lunch 250", "lunch sa carinderia, 270");
  // never a time ("at 10,").
  r"|(?<=[a-z],?\s)(?<!\b(?:at|by|around|before|after|until|from|on|in),?\s)"
  r"\d{2,}(?:[.,]\d+)?(?=\s*(?:[,;.!?]|$|\s(?:and|then|tapos|also|plus)\b)))",
  caseSensitive: false,
);

// The words that start a task.
final _taskCue = RegExp(
  r"\b(?:new task|add (?:a )?task|remind me to|i need to|i have to|"
  r"don'?t forget to|to-?do|kailangan kong?)\b",
  caseSensitive: false,
);

/// The runs of [text] the voice sheet lights up as it listens: money in the
/// income colour; task cues and spoken days and times in the accent.
/// Sorted, never overlapping (money wins a tie).
List<VoiceSpan> voiceHighlights(String text) {
  final raw = <VoiceSpan>[
    for (final m in _money.allMatches(text))
      (start: m.start, end: m.end, mark: VoiceMark.money),
    for (final m in _taskCue.allMatches(text))
      (start: m.start, end: m.end, mark: VoiceMark.task),
    for (final (s, e) in spokenWhenRanges(text))
      if (e > s) (start: s, end: e, mark: VoiceMark.task),
  ];
  raw.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    return a.mark == VoiceMark.money ? -1 : 1;
  });
  final out = <VoiceSpan>[];
  for (final s in raw) {
    if (out.isNotEmpty && s.start < out.last.end) continue;
    out.add(s);
  }
  return out;
}
