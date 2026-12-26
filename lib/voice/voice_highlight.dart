import 'spend_parser.dart';
import 'voice_shaper.dart';
import 'when_parser.dart';

/// What a highlighted run of live transcript is.
enum VoiceMark { task, money }

/// One run of transcript to light up: [start] to [end] in the text.
typedef VoiceSpan = ({int start, int end, VoiceMark mark});

/// Where the money in [text] was said: the numbers in it that [spends] came
/// from, so what lights up is what is logged.
Iterable<VoiceSpan> _money(String text, List<VoiceSpend> spends) sync* {
  final said = numbersIn(text).iterator;
  for (final spend in spends) {
    final value = double.parse(spend.amount);
    while (said.moveNext()) {
      final n = said.current;
      if (n.value != value) continue;
      yield (start: n.start, end: n.end, mark: VoiceMark.money);
      break;
    }
  }
}

// The words that start a task.
final _taskCue = RegExp(
  r"\b(?:new task|add (?:a )?task|remind me to|i need to|i have to|"
  r"don'?t forget to|to-?do|kailangan kong?)\b",
  caseSensitive: false,
);

/// The runs of [text] the voice sheet lights up as it listens: money in the
/// income colour; task cues and spoken days and times in the accent.
/// Sorted, never overlapping (money wins a tie). Pass the [spends] already
/// read from [text] to save reading it again.
List<VoiceSpan> voiceHighlights(String text, {List<VoiceSpend>? spends}) {
  // The sheet asks on every frame while words fade in.
  if (text != _lastText) {
    _lastText = text;
    _lastSpans = _highlights(text, spends ?? shapeVoiceMemo(text).spends);
  }
  return _lastSpans;
}

String? _lastText;
List<VoiceSpan> _lastSpans = const [];

List<VoiceSpan> _highlights(String text, List<VoiceSpend> spends) {
  final raw = <VoiceSpan>[
    ..._money(text, spends),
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
